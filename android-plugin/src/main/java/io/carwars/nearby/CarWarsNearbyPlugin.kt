package io.carwars.nearby

import android.content.Context
import android.net.wifi.WifiManager
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log
import android.view.Surface
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.UsedByGodot

/**
 * Godot v2 Android plugin `CarWarsNearby` (ADR 0014). Reached from GDScript only through the
 * `AndroidBridge` autoload. T-002 stub: haptics, external files dir, multicast lock, display
 * rotation. Nearby Connections arrive in T-009 (dependency already declared by the export plugin).
 * Callbacks from Play Services threads must be posted with `runOnRenderThread { emitSignal(...) }`.
 */
class CarWarsNearbyPlugin(godot: Godot) : GodotPlugin(godot) {

    private var multicastLock: WifiManager.MulticastLock? = null

    override fun getPluginName(): String = PLUGIN_NAME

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

    override fun onMainDestroy() {
        releaseMulticastLock()
        super.onMainDestroy()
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
        const val PLUGIN_VERSION = "0.1.0"
        private const val TAG = "CarWarsNearby"
    }
}
