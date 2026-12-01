package io.carwars.nearby

import android.Manifest

/**
 * Pure API-level permission table for Google Nearby Connections (specs/networking.md §6).
 * Unit-tested across API 26–36 in [NearbyPermissionsTest].
 */
object NearbyPermissions {
    fun requiredPermissions(sdkInt: Int): Array<String> = when {
        sdkInt >= 33 -> arrayOf(
            Manifest.permission.BLUETOOTH_SCAN,
            Manifest.permission.BLUETOOTH_ADVERTISE,
            Manifest.permission.BLUETOOTH_CONNECT,
            Manifest.permission.NEARBY_WIFI_DEVICES,
        )
        sdkInt >= 31 -> arrayOf(
            Manifest.permission.BLUETOOTH_SCAN,
            Manifest.permission.BLUETOOTH_ADVERTISE,
            Manifest.permission.BLUETOOTH_CONNECT,
            Manifest.permission.ACCESS_FINE_LOCATION,
        )
        else -> arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
    }

    /** Location services toggle must be ON on API <= 32 for BLE/Wi-Fi scanning. */
    fun needsLocationService(sdkInt: Int): Boolean = sdkInt <= 32
}
