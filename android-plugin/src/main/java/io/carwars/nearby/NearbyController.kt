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
import java.util.concurrent.atomic.AtomicInteger

/**
 * Google Play Services Nearby Connections (`P2P_POINT_TO_POINT`) controller (specs/networking.md
 * §5, T-009). Auto-accepts connections on both sides, tracks in-flight BYTES payloads with
 * backpressure dropping for fast packets, and forwards all callbacks via [Listener].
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

    @Volatile private var connectedEndpointId: String? = null
    @Volatile var maxInFlight: Int = DEFAULT_MAX_IN_FLIGHT

    fun getInFlightPayloads(): Int = inFlight.get().coerceAtLeast(0)

    fun startAdvertising(endpointName: String) {
        val opts = AdvertisingOptions.Builder().setStrategy(Strategy.P2P_POINT_TO_POINT).build()
        client.startAdvertising(endpointName, SERVICE_ID, lifecycleCallback, opts)
            .addOnSuccessListener { Log.i(TAG, "advertising started as $endpointName") }
            .addOnFailureListener { e ->
                Log.w(TAG, "startAdvertising failed: ${e.message}")
                listener.onConnectionError("advertise_failed:${e.message}")
            }
    }

    fun stopAdvertising() {
        client.stopAdvertising()
        Log.i(TAG, "advertising stopped")
    }

    fun startDiscovery() {
        val opts = DiscoveryOptions.Builder().setStrategy(Strategy.P2P_POINT_TO_POINT).build()
        client.startDiscovery(SERVICE_ID, discoveryCallback, opts)
            .addOnSuccessListener { Log.i(TAG, "discovery started") }
            .addOnFailureListener { e ->
                Log.w(TAG, "startDiscovery failed: ${e.message}")
                listener.onConnectionError("discovery_failed:${e.message}")
            }
    }

    fun stopDiscovery() {
        client.stopDiscovery()
        Log.i(TAG, "discovery stopped")
    }

    fun connectToHost(endpointId: String, localName: String) {
        Log.i(TAG, "requestConnection to $endpointId as $localName")
        client.requestConnection(localName, endpointId, lifecycleCallback)
            .addOnFailureListener { e ->
                Log.w(TAG, "requestConnection failed: ${e.message}")
                listener.onConnectionError("connect_failed:${e.message}")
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
                inFlight.decrementAndGet().coerceAtLeast(0)
            }
            Log.w(TAG, "sendPayload failed: ${e.message}")
        }
        return true
    }

    fun disconnect() {
        val prev = connectedEndpointId
        connectedEndpointId = null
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
            Log.i(TAG, "onEndpointFound id=$endpointId name=${info.endpointName}")
            listener.onHostFound(endpointId, info.endpointName)
        }

        override fun onEndpointLost(endpointId: String) {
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
                resetInFlight()
                client.stopAdvertising()
                client.stopDiscovery()
                listener.onPeerConnected(endpointId, name)
            } else {
                listener.onConnectionError("connection_rejected:$code")
            }
        }

        override fun onBandwidthChanged(endpointId: String, bandwidthInfo: BandwidthInfo) {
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
