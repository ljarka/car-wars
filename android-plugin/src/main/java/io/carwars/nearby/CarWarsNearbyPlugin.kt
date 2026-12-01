package io.carwars.nearby

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.net.wifi.WifiManager
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log
import android.view.Surface
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot

/**
 * Godot v2 Android plugin `CarWarsNearby` (ADR 0014, ADR 0020). Reached from GDScript only
 * through the `AndroidBridge` autoload: haptics, external files dir, multicast lock, display
 * rotation, and optional front-camera Face-Cam capture (Camera2 + hardware face crop).
 * Callbacks from background threads must be posted with `runOnRenderThread { emitSignal(...) }`.
 */
class CarWarsNearbyPlugin(godot: Godot) : GodotPlugin(godot) {

    private var multicastLock: WifiManager.MulticastLock? = null
    private var faceCam: FaceCamController? = null

    override fun getPluginName(): String = PLUGIN_NAME

    override fun getPluginSignals(): Set<SignalInfo> = setOf(
        SignalInfo(SIGNAL_CAMERA_PERMISSION, java.lang.Boolean::class.java),
        SignalInfo(SIGNAL_FACE_CAM_FRAME, ByteArray::class.java),
    )

    @UsedByGodot
    fun getPluginVersion(): String = PLUGIN_VERSION

    @UsedByGodot
    fun hasVibrator(): Boolean = vibrator()?.hasVibrator() == true

    @UsedByGodot
    fun vibrateWaveform(timingsMs: IntArray, amplitudes: IntArray, repeat: Int): Boolean {
        val problem = Waveform.validate(timingsMs, amplitudes, repeat)
        if (problem != null) {
            Log.w(TAG, "vibrateWaveform rejected: $problem")
            return false
        }
        val v = vibrator() ?: return false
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
        vibrator()?.cancel()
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
        multicastLock?.let { if (it.isHeld) it.release() }
    }

    /** Real display rotation 0..3 (`Surface.ROTATION_*`); Godot only reports the requested one. */
    @UsedByGodot
    fun getDisplayRotation(): Int {
        val act = activity ?: return -1
        val rotation = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            act.display?.rotation ?: return -1
        } else {
            @Suppress("DEPRECATION")
            act.windowManager.defaultDisplay.rotation
        }
        return when (rotation) {
            Surface.ROTATION_0, Surface.ROTATION_90, Surface.ROTATION_180, Surface.ROTATION_270 -> rotation
            else -> -1
        }
    }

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

    @UsedByGodot
    fun stopFaceCam() {
        faceCam?.stop()
    }

    @UsedByGodot
    fun updateFaceCamConfig(fps: Int, jpegQuality: Int, smoothing: Float) {
        faceCam?.updateConfig(fps, jpegQuality, smoothing)
    }

    override fun onMainRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>?,
        grantResults: IntArray?,
    ) {
        super.onMainRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_CAMERA_PERMISSION) {
            val granted = grantResults != null &&
                grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            runOnRenderThread { emitSignal(SIGNAL_CAMERA_PERMISSION, granted) }
        }
    }

    override fun onMainPause() {
        faceCam?.stop()
        super.onMainPause()
    }

    override fun onMainDestroy() {
        faceCam?.stop()
        faceCam = null
        releaseMulticastLock()
        super.onMainDestroy()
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

    private fun vibrator(): Vibrator? {
        val ctx = activity ?: return null
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (ctx.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            ctx.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }

    companion object {
        const val PLUGIN_NAME = "CarWarsNearby"
        const val PLUGIN_VERSION = "0.2.0"
        private const val TAG = "CarWarsNearby"
        private const val REQ_CAMERA_PERMISSION = 4201
        private const val SIGNAL_CAMERA_PERMISSION = "camera_permission_result"
        private const val SIGNAL_FACE_CAM_FRAME = "face_cam_frame"
    }
}
