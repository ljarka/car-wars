package io.carwars.nearby

import android.Manifest
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

class NearbyPermissionsTest {

    @Test
    fun `api 26 to 30 require fine location and location services`() {
        for (api in 26..30) {
            assertEquals(
                listOf(Manifest.permission.ACCESS_FINE_LOCATION),
                NearbyPermissions.requiredPermissions(api).toList(),
            )
            assertTrue(NearbyPermissions.needsLocationService(api))
        }
    }

    @Test
    fun `api 31 to 32 require bluetooth trio plus fine location`() {
        val want = setOf(
            Manifest.permission.BLUETOOTH_SCAN,
            Manifest.permission.BLUETOOTH_ADVERTISE,
            Manifest.permission.BLUETOOTH_CONNECT,
            Manifest.permission.ACCESS_FINE_LOCATION,
        )
        for (api in 31..32) {
            assertEquals(want, NearbyPermissions.requiredPermissions(api).toSet())
            assertTrue(NearbyPermissions.needsLocationService(api))
        }
    }

    @Test
    fun `api 33 to 36 require bluetooth trio plus nearby wifi devices and no location service`() {
        val want = setOf(
            Manifest.permission.BLUETOOTH_SCAN,
            Manifest.permission.BLUETOOTH_ADVERTISE,
            Manifest.permission.BLUETOOTH_CONNECT,
            Manifest.permission.NEARBY_WIFI_DEVICES,
        )
        for (api in 33..36) {
            assertEquals(want, NearbyPermissions.requiredPermissions(api).toSet())
            assertFalse(NearbyPermissions.needsLocationService(api))
        }
    }
}
