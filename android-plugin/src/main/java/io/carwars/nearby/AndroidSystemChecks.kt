package io.carwars.nearby

import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.content.Context
import android.content.Intent
import android.location.LocationManager
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.view.Surface
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability

/**
 * Android system/OEM checks and settings intents used by [CarWarsNearbyPlugin] (T-024).
 * Kept separate from the plugin facade so each file stays well under the 300-line cap.
 */
internal object AndroidSystemChecks {

    const val AVAIL_OK = "ok"
    const val AVAIL_UPDATE_REQUIRED = "update_required"
    const val AVAIL_DISABLED = "disabled"
    const val AVAIL_MISSING = "missing"
    const val AVAIL_UNAVAILABLE = "unavailable"

    fun getNearbyAvailability(context: Context): String {
        val code = runCatching {
            GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(context)
        }.getOrElse { return AVAIL_UNAVAILABLE }
        return mapPlayServicesCode(code)
    }

    internal fun mapPlayServicesCode(code: Int): String = when (code) {
        ConnectionResult.SUCCESS -> AVAIL_OK
        ConnectionResult.SERVICE_VERSION_UPDATE_REQUIRED,
        ConnectionResult.SERVICE_UPDATING -> AVAIL_UPDATE_REQUIRED
        ConnectionResult.SERVICE_DISABLED -> AVAIL_DISABLED
        ConnectionResult.SERVICE_MISSING -> AVAIL_MISSING
        else -> AVAIL_UNAVAILABLE
    }

    fun isLocationEnabled(context: Context): Boolean {
        if (!NearbyPermissions.needsLocationService(Build.VERSION.SDK_INT)) return true
        val lm = context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager ?: return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) lm.isLocationEnabled else true
    }

    fun isBluetoothEnabled(context: Context): Boolean {
        val bm = context.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager ?: return false
        return bm.adapter?.isEnabled == true
    }

    fun isWifiEnabled(context: Context): Boolean {
        val wm = context.applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
            ?: return false
        return wm.isWifiEnabled
    }

    fun requestEnableBluetooth(activity: Activity) {
        activity.runOnUiThread {
            runCatching { activity.startActivity(Intent(BluetoothAdapter.ACTION_REQUEST_ENABLE)) }
        }
    }

    fun openAppSettings(activity: Activity) {
        activity.runOnUiThread {
            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.fromParts("package", activity.packageName, null)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            runCatching { activity.startActivity(intent) }
        }
    }

    fun openLocationSettings(activity: Activity) {
        activity.runOnUiThread {
            val intent = Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            runCatching { activity.startActivity(intent) }
        }
    }

    fun getDisplayRotation(activity: Activity): Int {
        val rotation = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            activity.display?.rotation ?: return -1
        } else {
            @Suppress("DEPRECATION")
            activity.windowManager.defaultDisplay.rotation
        }
        return when (rotation) {
            Surface.ROTATION_0, Surface.ROTATION_90, Surface.ROTATION_180, Surface.ROTATION_270 -> rotation
            else -> -1
        }
    }

    fun vibrator(context: Context): Vibrator? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        (context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
    } else {
        @Suppress("DEPRECATION")
        context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
    }
}
