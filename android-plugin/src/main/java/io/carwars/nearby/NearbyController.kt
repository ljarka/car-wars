package io.carwars.nearby

import android.content.Context
import android.util.Log
import com.google.android.gms.nearby.Nearby
import com.google.android.gms.nearby.connection.AdvertisingOptions
import com.google.android.gms.nearby.connection.BandwidthInfo
import com.google.android.gms.nearby.connection.ConnectionInfo
import com.google.android.gms.nearby.connection.ConnectionLifecycleCallback
import com.google.android.gms.nearby.connection.ConnectionResolution
import com.google.android.gms.nearby.connection.ConnectionsClient
import com.google.android.gms.nearby.connection.ConnectionsStatusCodes
import com.google.android.gms.nearby.connection.DiscoveredEndpointInfo
import com.google.android.gms.nearby.connection.DiscoveryOptions
import com.google.android.gms.nearby.connection.EndpointDiscoveryCallback
import com.google.android.gms.nearby.connection.Payload
import com.google.android.gms.nearby.connection.PayloadCallback
import com.google.android.gms.nearby.connection.PayloadTransferUpdate
import com.google.android.gms.nearby.connection.Strategy
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger

/**
 * Google Play Services Nearby Connections (`P2P_POINT_TO_POINT`) controller (specs/networking.md
 * §5, T-009, hardened in T-024). Auto-accepts connections on both sides, tracks in-flight BYTES
 * payloads with backpressure dropping, guards stale async callbacks with [sessionGeneration], and
 * maps OEM/GMS errors through [NearbyErrorMapper].
 */
internal class NearbyController(
    context: Context,
    private val listener: Listener,
) {
    interface Listener {
        fun onHostFound(endpointId: String, hostName: String)
        fun onHostLost(endpointId: String)
        fun onPeerConnected(endpointId: String, peerName: String)
        fun onPeerDisconnected(endpointId: String)
        fun onPacketReceived(bytes: ByteArray)
        fun onBandwidthChanged(quality: Int)
        fun onConnectionError(reason: String)
    }

    private val client: ConnectionsClient = Nearby.getConnectionsClient(context)
    private val inFlight = AtomicInteger(0)
    private val trackedPayloads = ConcurrentHashMap.newKeySet<Long>()
    private val pendingNames = ConcurrentHashMap<String, String>()
    private val sessionGeneration = AtomicInteger(0)
    private val advertising = AtomicBoolean(false)
    private val discovering = AtomicBoolean(false)

    @Volatile private var connectedEndpointId: String? = null
    @Volatile var maxInFlight: Int = DEFAULT_MAX_IN_FLIGHT
        private set

    fun setMaxInFlight(value: Int) {
        maxInFlight = value.coerceIn(1, 12)
    }

    fun getInFlightPayloads(): Int = inFlight.get().coerceAtLeast(0)

    fun startAdvertising(endpointName: String) {
        if (advertising.getAndSet(false)) {
            client.stopAdvertising()
        }
        val gen = sessionGeneration.incrementAndGet()
        val opts = AdvertisingOptions.Builder().setStrategy(Strategy.P2P_POINT_TO_POINT).build()
        client.startAdvertising(endpointName, SERVICE_ID, lifecycleCallback, opts)
            .addOnSuccessListener {
                if (sessionGeneration.get() != gen) {
                    client.stopAdvertising()
                    return@addOnSuccessListener
                }
                advertising.set(true)
                Log.i(TAG, "advertising started as $endpointName (gen=$gen)")
            }
            .addOnFailureListener { e ->
                if (sessionGeneration.get() != gen) return@addOnFailureListener
                advertising.set(false)
                val cat = NearbyErrorMapper.classifyThrowable(e)
                Log.w(TAG, "startAdvertising failed ($cat): ${e.message}")
                listener.onConnectionError(NearbyErrorMapper.formatReason("advertise", cat, e.message))
            }
    }

    fun stopAdvertising() {
        advertising.set(false)
        client.stopAdvertising()
        Log.i(TAG, "advertising stopped")
    }

    fun startDiscovery() {
        if (discovering.getAndSet(false)) {
            client.stopDiscovery()
        }
        val gen = sessionGeneration.incrementAndGet()
        val opts = DiscoveryOptions.Builder().setStrategy(Strategy.P2P_POINT_TO_POINT).build()
        client.startDiscovery(SERVICE_ID, discoveryCallback, opts)
            .addOnSuccessListener {
                if (sessionGeneration.get() != gen) {
                    client.stopDiscovery()
                    return@addOnSuccessListener
                }
                discovering.set(true)
                Log.i(TAG, "discovery started (gen=$gen)")
            }
            .addOnFailureListener { e ->
                if (sessionGeneration.get() != gen) return@addOnFailureListener
                discovering.set(false)
                val cat = NearbyErrorMapper.classifyThrowable(e)
                Log.w(TAG, "startDiscovery failed ($cat): ${e.message}")
                listener.onConnectionError(NearbyErrorMapper.formatReason("discovery", cat, e.message))
            }
    }

    fun stopDiscovery() {
        discovering.set(false)
        client.stopDiscovery()
        Log.i(TAG, "discovery stopped")
    }

    fun connectToHost(endpointId: String, localName: String) {
        val gen = sessionGeneration.get()
        Log.i(TAG, "requestConnection to $endpointId as $localName (gen=$gen)")
        client.requestConnection(localName, endpointId, lifecycleCallback)
            .addOnFailureListener { e ->
                if (sessionGeneration.get() != gen) return@addOnFailureListener
                val cat = NearbyErrorMapper.classifyThrowable(e)
                Log.w(TAG, "requestConnection failed ($cat): ${e.message}")
                listener.onConnectionError(NearbyErrorMapper.formatReason("connect", cat, e.message))
            }
    }

    fun sendPacket(bytes: ByteArray, reliableOnly: Boolean): Boolean {
        val ep = connectedEndpointId ?: return false
        if (!reliableOnly && inFlight.get() > maxInFlight) {
            return false
        }
        val payload = Payload.fromBytes(bytes)
        trackedPayloads.add(payload.id)
        inFlight.incrementAndGet()
        client.sendPayload(ep, payload).addOnFailureListener { e ->
            if (trackedPayloads.remove(payload.id)) {
                val next = inFlight.decrementAndGet()
                if (next < 0) inFlight.set(0)
            }
            Log.w(TAG, "sendPayload failed: ${e.message}")
        }
        return true
    }

    fun disconnect() {
        val prev = connectedEndpointId
        sessionGeneration.incrementAndGet()
        connectedEndpointId = null
        advertising.set(false)
        discovering.set(false)
        resetInFlight()
        pendingNames.clear()
        client.stopAdvertising()
        client.stopDiscovery()
        client.stopAllEndpoints()
        Log.i(TAG, "disconnect (prev=$prev)")
    }

    private fun resetInFlight() {
        trackedPayloads.clear()
        inFlight.set(0)
    }

    private val discoveryCallback = object : EndpointDiscoveryCallback() {
        override fun onEndpointFound(endpointId: String, info: DiscoveredEndpointInfo) {
            if (!discovering.get()) return
            Log.i(TAG, "onEndpointFound id=$endpointId name=${info.endpointName}")
            listener.onHostFound(endpointId, info.endpointName)
        }

        override fun onEndpointLost(endpointId: String) {
            if (!discovering.get()) return
            Log.i(TAG, "onEndpointLost id=$endpointId")
            listener.onHostLost(endpointId)
        }
    }

    private val lifecycleCallback = object : ConnectionLifecycleCallback() {
        override fun onConnectionInitiated(endpointId: String, info: ConnectionInfo) {
            Log.i(TAG, "onConnectionInitiated id=$endpointId name=${info.endpointName}")
            if (connectedEndpointId != null) {
                client.rejectConnection(endpointId)
                return
            }
            pendingNames[endpointId] = info.endpointName
            client.acceptConnection(endpointId, payloadCallback)
        }

        override fun onConnectionResult(endpointId: String, result: ConnectionResolution) {
            val code = result.status.statusCode
            Log.i(TAG, "onConnectionResult id=$endpointId status=$code")
            val name = pendingNames.remove(endpointId) ?: "Peer"
            if (code == ConnectionsStatusCodes.STATUS_OK) {
                connectedEndpointId = endpointId
                advertising.set(false)
                discovering.set(false)
                resetInFlight()
                client.stopAdvertising()
                client.stopDiscovery()
                listener.onPeerConnected(endpointId, name)
            } else {
                val cat = NearbyErrorMapper.classifyStatusCode(code)
                listener.onConnectionError(NearbyErrorMapper.formatReason("result", cat, code.toString()))
            }
        }

        override fun onBandwidthChanged(endpointId: String, bandwidthInfo: BandwidthInfo) {
            if (connectedEndpointId != endpointId) return
            Log.i(TAG, "onBandwidthChanged id=$endpointId quality=${bandwidthInfo.quality}")
            listener.onBandwidthChanged(bandwidthInfo.quality)
        }

        override fun onDisconnected(endpointId: String) {
            Log.i(TAG, "onDisconnected id=$endpointId")
            if (connectedEndpointId == endpointId) {
                connectedEndpointId = null
                resetInFlight()
                listener.onPeerDisconnected(endpointId)
            }
        }
    }

    private val payloadCallback = object : PayloadCallback() {
        override fun onPayloadReceived(endpointId: String, payload: Payload) {
            if (connectedEndpointId != endpointId) return
            val bytes = payload.asBytes() ?: return
            listener.onPacketReceived(bytes)
        }

        override fun onPayloadTransferUpdate(endpointId: String, update: PayloadTransferUpdate) {
            when (update.status) {
                PayloadTransferUpdate.Status.SUCCESS,
                PayloadTransferUpdate.Status.FAILURE,
                PayloadTransferUpdate.Status.CANCELED -> {
                    if (trackedPayloads.remove(update.payloadId)) {
                        val next = inFlight.decrementAndGet()
                        if (next < 0) inFlight.set(0)
                    }
                }
            }
        }
    }

    companion object {
        const val SERVICE_ID = "io.carwars.p2p.v1"
        const val DEFAULT_MAX_IN_FLIGHT = 3
        private const val TAG = "CarWarsNearby"
    }
}
