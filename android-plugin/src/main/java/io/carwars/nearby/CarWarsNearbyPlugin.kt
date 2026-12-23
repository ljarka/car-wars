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
 * Face-Cam Camera2 capture, rear-camera QR scanner, OEM/system checks, and Google Nearby P2P.
 */
class CarWarsNearbyPlugin(godot: Godot) : GodotPlugin(godot) {

    private var multicastLock: WifiManager.MulticastLock? = null
    private var reacquireMulticastOnResume: Boolean = false
    private var faceCam: FaceCamController? = null
    private var qrScanner: QrScannerController? = null
    private var nearby: NearbyController? = null

    override fun getPluginName(): String = PluginSignals.PLUGIN_NAME

    override fun onMainCreate(activity: android.app.Activity?): android.view.View? {
        activity?.let { CrashReport.install(it.applicationContext, PluginSignals.PLUGIN_VERSION) }
        return super.onMainCreate(activity)
    }

    override fun getPluginSignals(): Set<SignalInfo> = PluginSignals.all()

    @UsedByGodot fun getPluginVersion(): String = PluginSignals.PLUGIN_VERSION

    @UsedByGodot
    fun hasVibrator(): Boolean = activity?.let { AndroidSystemChecks.vibrator(it)?.hasVibrator() } == true

    @UsedByGodot
    fun vibrateWaveform(timingsMs: IntArray, amplitudes: IntArray, repeat: Int): Boolean {
        val problem = Waveform.validate(timingsMs, amplitudes, repeat)
        if (problem != null) {
            Log.w(PluginSignals.TAG, "vibrateWaveform rejected: $problem")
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
        val lock = multicastLock ?: wifi.createMulticastLock(PluginSignals.TAG).also {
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
            runOnRenderThread { emitSignal(PluginSignals.CAMERA_PERMISSION, true) }
            return
        }
        act.runOnUiThread {
            act.requestPermissions(arrayOf(Manifest.permission.CAMERA), PluginSignals.REQ_CAMERA_PERMISSION)
        }
    }

    @UsedByGodot fun hasFrontCamera(): Boolean = ensureFaceCam()?.hasFrontCamera() == true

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

    @UsedByGodot fun hasQrScanner(): Boolean = ensureQrScanner().hasCamera()

    @UsedByGodot
    fun startQrScan(): Boolean {
        val act = activity ?: return false
        if (!hasCameraPermission()) {
            act.runOnUiThread {
                act.requestPermissions(
                    arrayOf(Manifest.permission.CAMERA),
                    PluginSignals.REQ_QR_CAMERA_PERMISSION,
                )
            }
            return true
        }
        return ensureQrScanner().start()
    }

    @UsedByGodot fun cancelQrScan() { qrScanner?.cancel() }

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
            runOnRenderThread { emitSignal(PluginSignals.PERMISSIONS_RESULT, true) }
            return
        }
        val perms = NearbyPermissions.requiredPermissions(Build.VERSION.SDK_INT)
        act.runOnUiThread { act.requestPermissions(perms, PluginSignals.REQ_WIRELESS_PERMISSIONS) }
    }

    @UsedByGodot
    fun getNearbyAvailability(): String =
        activity?.let { AndroidSystemChecks.getNearbyAvailability(it) } ?: AndroidSystemChecks.AVAIL_UNAVAILABLE

    @UsedByGodot fun isLocationEnabled(): Boolean = activity?.let { AndroidSystemChecks.isLocationEnabled(it) } ?: false
    @UsedByGodot fun isBluetoothEnabled(): Boolean = activity?.let { AndroidSystemChecks.isBluetoothEnabled(it) } ?: false
    @UsedByGodot fun isWifiEnabled(): Boolean = activity?.let { AndroidSystemChecks.isWifiEnabled(it) } ?: false
    @UsedByGodot fun requestEnableBluetooth() { activity?.let { AndroidSystemChecks.requestEnableBluetooth(it) } }
    @UsedByGodot fun openAppSettings() { activity?.let { AndroidSystemChecks.openAppSettings(it) } }
    @UsedByGodot fun openLocationSettings() { activity?.let { AndroidSystemChecks.openLocationSettings(it) } }
    @UsedByGodot fun setNearbyMaxInFlight(maxInFlight: Int) { ensureNearby()?.setMaxInFlight(maxInFlight) }
    @UsedByGodot fun startAdvertising(playerName: String) { ensureNearby()?.startAdvertising(playerName) }
    @UsedByGodot fun stopAdvertising() { nearby?.stopAdvertising() }
    @UsedByGodot fun startDiscovery() { ensureNearby()?.startDiscovery() }
    @UsedByGodot fun stopDiscovery() { nearby?.stopDiscovery() }
    @UsedByGodot fun connectToHost(endpointId: String, playerName: String) { ensureNearby()?.connectToHost(endpointId, playerName) }
    @UsedByGodot fun sendPacket(bytes: ByteArray, reliableOnly: Boolean): Boolean = nearby?.sendPacket(bytes, reliableOnly) == true
    @UsedByGodot fun getInFlightPayloads(): Int = nearby?.getInFlightPayloads() ?: 0
    // Not `disconnect`: Godot resolves Object.disconnect(signal, callable) first and crashes on 0 args.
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
            PluginSignals.REQ_CAMERA_PERMISSION ->
                runOnRenderThread { emitSignal(PluginSignals.CAMERA_PERMISSION, granted) }
            PluginSignals.REQ_WIRELESS_PERMISSIONS ->
                runOnRenderThread { emitSignal(PluginSignals.PERMISSIONS_RESULT, granted) }
            PluginSignals.REQ_QR_CAMERA_PERMISSION -> if (granted) {
                ensureQrScanner().start()
            } else {
                runOnRenderThread { emitSignal(PluginSignals.QR_SCAN_ERROR, "denied") }
            }
        }
    }

    override fun onMainPause() {
        faceCam?.stop()
        qrScanner?.cancel()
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
        runOnRenderThread { emitSignal(PluginSignals.APP_RESUMED) }
    }

    override fun onMainDestroy() {
        faceCam?.stop()
        faceCam = null
        qrScanner?.cancel()
        qrScanner = null
        nearby?.disconnect()
        nearby = null
        releaseMulticastLock()
        super.onMainDestroy()
    }

    private fun ensureQrScanner(): QrScannerController =
        qrScanner ?: QrScannerController(
            activityProvider = { activity },
            displayRotationProvider = { getDisplayRotation() },
            onScanned = { text -> runOnRenderThread { emitSignal(PluginSignals.QR_SCANNED, text) } },
            onCancelled = { runOnRenderThread { emitSignal(PluginSignals.QR_SCAN_CANCELLED) } },
            onError = { err -> runOnRenderThread { emitSignal(PluginSignals.QR_SCAN_ERROR, err) } },
        ).also { qrScanner = it }

    private fun ensureNearby(): NearbyController? {
        nearby?.let { return it }
        val ctx = activity ?: return null
        return NearbyController(ctx, object : NearbyController.Listener {
            override fun onHostFound(endpointId: String, hostName: String) =
                runOnRenderThread { emitSignal(PluginSignals.HOST_FOUND, endpointId, hostName) }
            override fun onHostLost(endpointId: String) =
                runOnRenderThread { emitSignal(PluginSignals.HOST_LOST, endpointId) }
            override fun onPeerConnected(endpointId: String, peerName: String) =
                runOnRenderThread { emitSignal(PluginSignals.PEER_CONNECTED, endpointId, peerName) }
            override fun onPeerDisconnected(endpointId: String) =
                runOnRenderThread { emitSignal(PluginSignals.PEER_DISCONNECTED, endpointId) }
            override fun onPacketReceived(bytes: ByteArray) =
                runOnRenderThread { emitSignal(PluginSignals.PACKET_RECEIVED, bytes) }
            override fun onBandwidthChanged(quality: Int) =
                runOnRenderThread { emitSignal(PluginSignals.BANDWIDTH_CHANGED, quality) }
            override fun onConnectionError(reason: String) =
                runOnRenderThread { emitSignal(PluginSignals.CONNECTION_ERROR, reason) }
        }).also { nearby = it }
    }

    private fun ensureFaceCam(): FaceCamController? {
        faceCam?.let { return it }
        val ctx = activity?.applicationContext ?: return null
        return FaceCamController(
            context = ctx,
            displayRotationProvider = { getDisplayRotation() },
            onFrame = { bytes -> runOnRenderThread { emitSignal(PluginSignals.FACE_CAM_FRAME, bytes) } },
        ).also { faceCam = it }
    }

    companion object {
        const val PLUGIN_NAME = PluginSignals.PLUGIN_NAME
        const val PLUGIN_VERSION = PluginSignals.PLUGIN_VERSION
    }
}
