package io.carwars.nearby

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.net.wifi.WifiManager
import android.os.Build
import android.os.VibrationEffect
import android.util.Log
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot

/**
 * Godot v2 Android plugin `CarWarsNearby` (ADR 0014, ADR 0020, T-009, T-024). Reached from
 * GDScript only through `AndroidBridge`: haptics, files dir, multicast lock, display rotation,
 * Face-Cam Camera2 capture, OEM/system checks, and Google Nearby Connections 1-tap P2P.
 */
class CarWarsNearbyPlugin(godot: Godot) : GodotPlugin(godot) {

    private var multicastLock: WifiManager.MulticastLock? = null
    private var reacquireMulticastOnResume: Boolean = false
    private var faceCam: FaceCamController? = null
    private var nearby: NearbyController? = null

    override fun getPluginName(): String = PLUGIN_NAME

    override fun onMainCreate(activity: android.app.Activity?): android.view.View? {
        activity?.let { CrashReport.install(it.applicationContext, PLUGIN_VERSION) }
        return super.onMainCreate(activity)
    }

    override fun getPluginSignals(): Set<SignalInfo> = setOf(
        SignalInfo(SIGNAL_CAMERA_PERMISSION, java.lang.Boolean::class.java),
        SignalInfo(SIGNAL_FACE_CAM_FRAME, ByteArray::class.java),
        SignalInfo(SIGNAL_PERMISSIONS_RESULT, java.lang.Boolean::class.java),
        SignalInfo(SIGNAL_HOST_FOUND, String::class.java, String::class.java),
        SignalInfo(SIGNAL_HOST_LOST, String::class.java),
        SignalInfo(SIGNAL_PEER_CONNECTED, String::class.java, String::class.java),
        SignalInfo(SIGNAL_PEER_DISCONNECTED, String::class.java),
        SignalInfo(SIGNAL_PACKET_RECEIVED, ByteArray::class.java),
        SignalInfo(SIGNAL_BANDWIDTH_CHANGED, java.lang.Integer::class.java),
        SignalInfo(SIGNAL_CONNECTION_ERROR, String::class.java),
        SignalInfo(SIGNAL_APP_RESUMED),
    )

    @UsedByGodot
    fun getPluginVersion(): String = PLUGIN_VERSION

    @UsedByGodot
    fun hasVibrator(): Boolean = activity?.let { AndroidSystemChecks.vibrator(it)?.hasVibrator() } == true

    @UsedByGodot
    fun vibrateWaveform(timingsMs: IntArray, amplitudes: IntArray, repeat: Int): Boolean {
        val problem = Waveform.validate(timingsMs, amplitudes, repeat)
        if (problem != null) {
            Log.w(TAG, "vibrateWaveform rejected: $problem")
            return false
        }
        val v = activity?.let { AndroidSystemChecks.vibrator(it) } ?: return false
        if (!v.hasVibrator()) return false
        val timings = Waveform.toLongTimings(timingsMs)
        val effect = if (v.hasAmplitudeControl()) {
            VibrationEffect.createWaveform(timings, amplitudes, repeat)
        } else {
            VibrationEffect.createWaveform(timings, repeat)
        }
        v.vibrate(effect)
        return true
    }

    @UsedByGodot
    fun cancelVibration() {
        activity?.let { AndroidSystemChecks.vibrator(it)?.cancel() }
    }

    @UsedByGodot
    fun getExternalFilesDir(): String {
        val ctx = activity ?: return ""
        return (ctx.getExternalFilesDir(null) ?: ctx.filesDir).absolutePath
    }

    @UsedByGodot
    fun acquireMulticastLock(): Boolean {
        val ctx = activity ?: return false
        val wifi = ctx.applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
            ?: return false
        val lock = multicastLock ?: wifi.createMulticastLock(TAG).also {
            it.setReferenceCounted(false)
            multicastLock = it
        }
        if (!lock.isHeld) lock.acquire()
        return lock.isHeld
    }

    @UsedByGodot
    fun releaseMulticastLock() {
        reacquireMulticastOnResume = false
        multicastLock?.let { if (it.isHeld) it.release() }
    }

    @UsedByGodot
    fun getDisplayRotation(): Int = activity?.let { AndroidSystemChecks.getDisplayRotation(it) } ?: -1

    @UsedByGodot
    fun hasCameraPermission(): Boolean {
        val act = activity ?: return false
        return act.checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED
    }

    @UsedByGodot
    fun requestCameraPermission() {
        val act = activity ?: return
        if (hasCameraPermission()) {
            runOnRenderThread { emitSignal(SIGNAL_CAMERA_PERMISSION, true) }
            return
        }
        act.runOnUiThread {
            act.requestPermissions(arrayOf(Manifest.permission.CAMERA), REQ_CAMERA_PERMISSION)
        }
    }

    @UsedByGodot
    fun hasFrontCamera(): Boolean = ensureFaceCam()?.hasFrontCamera() == true

    @UsedByGodot
    fun startFaceCam(fps: Int, jpegQuality: Int, smoothing: Float): Boolean {
        if (!hasCameraPermission()) return false
        return ensureFaceCam()?.start(fps, jpegQuality, smoothing) == true
    }

    @UsedByGodot fun stopFaceCam() { faceCam?.stop() }

    @UsedByGodot
    fun updateFaceCamConfig(fps: Int, jpegQuality: Int, smoothing: Float) {
        faceCam?.updateConfig(fps, jpegQuality, smoothing)
    }

    @UsedByGodot
    fun hasWirelessPermissions(): Boolean {
        val act = activity ?: return false
        return NearbyPermissions.requiredPermissions(Build.VERSION.SDK_INT).all {
            act.checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED
        }
    }

    @UsedByGodot
    fun requestWirelessPermissions() {
        val act = activity ?: return
        if (hasWirelessPermissions()) {
            runOnRenderThread { emitSignal(SIGNAL_PERMISSIONS_RESULT, true) }
            return
        }
        val perms = NearbyPermissions.requiredPermissions(Build.VERSION.SDK_INT)
        act.runOnUiThread { act.requestPermissions(perms, REQ_WIRELESS_PERMISSIONS) }
    }

    @UsedByGodot
    fun getNearbyAvailability(): String =
        activity?.let { AndroidSystemChecks.getNearbyAvailability(it) } ?: AndroidSystemChecks.AVAIL_UNAVAILABLE

    @UsedByGodot
    fun isLocationEnabled(): Boolean = activity?.let { AndroidSystemChecks.isLocationEnabled(it) } ?: false

    @UsedByGodot
    fun isBluetoothEnabled(): Boolean = activity?.let { AndroidSystemChecks.isBluetoothEnabled(it) } ?: false

    @UsedByGodot
    fun isWifiEnabled(): Boolean = activity?.let { AndroidSystemChecks.isWifiEnabled(it) } ?: false

    @UsedByGodot
    fun requestEnableBluetooth() { activity?.let { AndroidSystemChecks.requestEnableBluetooth(it) } }

    @UsedByGodot
    fun openAppSettings() { activity?.let { AndroidSystemChecks.openAppSettings(it) } }

    @UsedByGodot
    fun openLocationSettings() { activity?.let { AndroidSystemChecks.openLocationSettings(it) } }

    @UsedByGodot
    fun setNearbyMaxInFlight(maxInFlight: Int) { ensureNearby()?.setMaxInFlight(maxInFlight) }

    @UsedByGodot fun startAdvertising(playerName: String) { ensureNearby()?.startAdvertising(playerName) }
    @UsedByGodot fun stopAdvertising() { nearby?.stopAdvertising() }
    @UsedByGodot fun startDiscovery() { ensureNearby()?.startDiscovery() }
    @UsedByGodot fun stopDiscovery() { nearby?.stopDiscovery() }
    @UsedByGodot fun connectToHost(endpointId: String, playerName: String) { ensureNearby()?.connectToHost(endpointId, playerName) }
    @UsedByGodot fun sendPacket(bytes: ByteArray, reliableOnly: Boolean): Boolean = nearby?.sendPacket(bytes, reliableOnly) == true
    @UsedByGodot fun getInFlightPayloads(): Int = nearby?.getInFlightPayloads() ?: 0
    // Not `disconnect`: Godot resolves Object.disconnect(signal, callable) first and the release
    // template crashes (CowData index) when it is called with 0 args.
    @UsedByGodot fun disconnectNearby() { nearby?.disconnect() }

    override fun onMainRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>?,
        grantResults: IntArray?,
    ) {
        super.onMainRequestPermissionsResult(requestCode, permissions, grantResults)
        val granted = grantResults != null && grantResults.isNotEmpty() &&
            grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        when (requestCode) {
            REQ_CAMERA_PERMISSION -> runOnRenderThread { emitSignal(SIGNAL_CAMERA_PERMISSION, granted) }
            REQ_WIRELESS_PERMISSIONS -> runOnRenderThread { emitSignal(SIGNAL_PERMISSIONS_RESULT, granted) }
        }
    }

    override fun onMainPause() {
        faceCam?.stop()
        val held = multicastLock?.isHeld == true
        reacquireMulticastOnResume = held
        if (held) multicastLock?.release()
        super.onMainPause()
    }

    override fun onMainResume() {
        super.onMainResume()
        if (reacquireMulticastOnResume) {
            reacquireMulticastOnResume = false
            acquireMulticastLock()
        }
        runOnRenderThread { emitSignal(SIGNAL_APP_RESUMED) }
    }

    override fun onMainDestroy() {
        faceCam?.stop()
        faceCam = null
        nearby?.disconnect()
        nearby = null
        releaseMulticastLock()
        super.onMainDestroy()
    }

    private fun ensureNearby(): NearbyController? {
        nearby?.let { return it }
        val ctx = activity ?: return null
        return NearbyController(ctx, object : NearbyController.Listener {
            override fun onHostFound(endpointId: String, hostName: String) =
                runOnRenderThread { emitSignal(SIGNAL_HOST_FOUND, endpointId, hostName) }
            override fun onHostLost(endpointId: String) =
                runOnRenderThread { emitSignal(SIGNAL_HOST_LOST, endpointId) }
            override fun onPeerConnected(endpointId: String, peerName: String) =
                runOnRenderThread { emitSignal(SIGNAL_PEER_CONNECTED, endpointId, peerName) }
            override fun onPeerDisconnected(endpointId: String) =
                runOnRenderThread { emitSignal(SIGNAL_PEER_DISCONNECTED, endpointId) }
            override fun onPacketReceived(bytes: ByteArray) =
                runOnRenderThread { emitSignal(SIGNAL_PACKET_RECEIVED, bytes) }
            override fun onBandwidthChanged(quality: Int) =
                runOnRenderThread { emitSignal(SIGNAL_BANDWIDTH_CHANGED, quality) }
            override fun onConnectionError(reason: String) =
                runOnRenderThread { emitSignal(SIGNAL_CONNECTION_ERROR, reason) }
        }).also { nearby = it }
    }

    private fun ensureFaceCam(): FaceCamController? {
        val existing = faceCam
        if (existing != null) return existing
        val ctx = activity?.applicationContext ?: return null
        return FaceCamController(
            context = ctx,
            displayRotationProvider = { getDisplayRotation() },
            onFrame = { bytes -> runOnRenderThread { emitSignal(SIGNAL_FACE_CAM_FRAME, bytes) } },
        ).also { faceCam = it }
    }

    companion object {
        const val PLUGIN_NAME = "CarWarsNearby"
        const val PLUGIN_VERSION = "0.4.0"
        private const val TAG = "CarWarsNearby"
        private const val REQ_CAMERA_PERMISSION = 4201
        private const val REQ_WIRELESS_PERMISSIONS = 4202
        private const val SIGNAL_CAMERA_PERMISSION = "camera_permission_result"
        private const val SIGNAL_FACE_CAM_FRAME = "face_cam_frame"
        private const val SIGNAL_PERMISSIONS_RESULT = "permissions_result"
        private const val SIGNAL_HOST_FOUND = "host_found"
        private const val SIGNAL_HOST_LOST = "host_lost"
        private const val SIGNAL_PEER_CONNECTED = "peer_connected"
        private const val SIGNAL_PEER_DISCONNECTED = "peer_disconnected"
        private const val SIGNAL_PACKET_RECEIVED = "packet_received"
        private const val SIGNAL_BANDWIDTH_CHANGED = "bandwidth_changed"
        private const val SIGNAL_CONNECTION_ERROR = "connection_error"
        private const val SIGNAL_APP_RESUMED = "app_resumed"
    }
}
