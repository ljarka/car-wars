package io.carwars.nearby

import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.api.ApiException
import com.google.android.gms.common.api.CommonStatusCodes
import com.google.android.gms.common.api.Status
import com.google.android.gms.nearby.connection.ConnectionsStatusCodes
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Test

class NearbyErrorMapperTest {

    @Test
    fun `maps Nearby and GMS status codes to canonical OEM categories`() {
        assertEquals(
            NearbyErrorMapper.PLAY_SERVICES_UPDATE,
            NearbyErrorMapper.classifyStatusCode(CommonStatusCodes.SERVICE_VERSION_UPDATE_REQUIRED),
        )
        assertEquals(
            NearbyErrorMapper.NEARBY_DISABLED,
            NearbyErrorMapper.classifyStatusCode(ConnectionsStatusCodes.STATUS_BLUETOOTH_ERROR),
        )
        assertEquals(
            NearbyErrorMapper.NEARBY_DISABLED,
            NearbyErrorMapper.classifyStatusCode(ConnectionsStatusCodes.STATUS_RADIO_ERROR),
        )
        assertEquals(
            NearbyErrorMapper.ALREADY_ACTIVE,
            NearbyErrorMapper.classifyStatusCode(ConnectionsStatusCodes.STATUS_ALREADY_ADVERTISING),
        )
        assertEquals(
            NearbyErrorMapper.ALREADY_ACTIVE,
            NearbyErrorMapper.classifyStatusCode(ConnectionsStatusCodes.STATUS_ALREADY_DISCOVERING),
        )
        assertEquals(
            NearbyErrorMapper.ENDPOINT_IO,
            NearbyErrorMapper.classifyStatusCode(ConnectionsStatusCodes.STATUS_ENDPOINT_IO_ERROR),
        )
        assertEquals(
            NearbyErrorMapper.REJECTED,
            NearbyErrorMapper.classifyStatusCode(ConnectionsStatusCodes.STATUS_CONNECTION_REJECTED),
        )
        assertEquals(
            NearbyErrorMapper.GENERIC,
            NearbyErrorMapper.classifyStatusCode(99999),
        )
    }

    @Test
    fun `classifies ApiException and fallback throwable messages`() {
        val apiErr = ApiException(Status(ConnectionsStatusCodes.STATUS_BLUETOOTH_ERROR))
        assertEquals(NearbyErrorMapper.NEARBY_DISABLED, NearbyErrorMapper.classifyThrowable(apiErr))
        assertEquals(
            NearbyErrorMapper.PLAY_SERVICES_UPDATE,
            NearbyErrorMapper.classifyThrowable(IllegalStateException("service_version update needed")),
        )
        assertEquals(
            NearbyErrorMapper.GENERIC,
            NearbyErrorMapper.classifyThrowable(RuntimeException("unexpected")),
        )
    }

    @Test
    fun `maps Play Services availability codes`() {
        assertEquals(AndroidSystemChecks.AVAIL_OK, AndroidSystemChecks.mapPlayServicesCode(ConnectionResult.SUCCESS))
        assertEquals(
            AndroidSystemChecks.AVAIL_UPDATE_REQUIRED,
            AndroidSystemChecks.mapPlayServicesCode(ConnectionResult.SERVICE_VERSION_UPDATE_REQUIRED),
        )
        assertEquals(
            AndroidSystemChecks.AVAIL_DISABLED,
            AndroidSystemChecks.mapPlayServicesCode(ConnectionResult.SERVICE_DISABLED),
        )
        assertEquals(
            AndroidSystemChecks.AVAIL_MISSING,
            AndroidSystemChecks.mapPlayServicesCode(ConnectionResult.SERVICE_MISSING),
        )
    }
}
