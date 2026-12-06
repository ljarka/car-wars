package io.carwars.nearby

import com.google.android.gms.common.api.ApiException
import com.google.android.gms.common.api.CommonStatusCodes
import com.google.android.gms.nearby.connection.ConnectionsStatusCodes

/**
 * Pure classification of Nearby Connections status codes & exceptions into stable error keys
 * for localized OEM UX hints (T-024). Covered by `NearbyErrorMapperTest`.
 */
object NearbyErrorMapper {

    const val PLAY_SERVICES_UPDATE = "play_services_update"
    const val NEARBY_DISABLED = "nearby_disabled"
    const val ALREADY_ACTIVE = "already_active"
    const val ENDPOINT_IO = "endpoint_io"
    const val REJECTED = "rejected"
    const val GENERIC = "generic"

    fun classifyStatusCode(code: Int): String = when (code) {
        CommonStatusCodes.SERVICE_VERSION_UPDATE_REQUIRED,
        CommonStatusCodes.API_NOT_CONNECTED,
        ConnectionsStatusCodes.API_CONNECTION_FAILED_ALREADY_IN_USE -> PLAY_SERVICES_UPDATE

        CommonStatusCodes.SERVICE_DISABLED,
        ConnectionsStatusCodes.STATUS_BLUETOOTH_ERROR,
        ConnectionsStatusCodes.STATUS_RADIO_ERROR -> NEARBY_DISABLED

        ConnectionsStatusCodes.STATUS_ALREADY_ADVERTISING,
        ConnectionsStatusCodes.STATUS_ALREADY_DISCOVERING,
        ConnectionsStatusCodes.STATUS_ALREADY_CONNECTED_TO_ENDPOINT -> ALREADY_ACTIVE

        ConnectionsStatusCodes.STATUS_ENDPOINT_IO_ERROR,
        ConnectionsStatusCodes.STATUS_ENDPOINT_UNKNOWN,
        ConnectionsStatusCodes.STATUS_OUT_OF_ORDER_API_CALL -> ENDPOINT_IO

        ConnectionsStatusCodes.STATUS_CONNECTION_REJECTED -> REJECTED
        else -> GENERIC
    }

    fun classifyThrowable(t: Throwable): String {
        if (t is ApiException) {
            return classifyStatusCode(t.statusCode)
        }
        val msg = t.message?.lowercase().orEmpty()
        return when {
            "update" in msg || "service_version" in msg -> PLAY_SERVICES_UPDATE
            "bluetooth" in msg || "disabled" in msg || "radio" in msg -> NEARBY_DISABLED
            "already" in msg -> ALREADY_ACTIVE
            else -> GENERIC
        }
    }

    fun formatReason(stage: String, category: String, detail: String? = null): String {
        val clean = detail?.trim().orEmpty()
        return if (clean.isEmpty()) "$category:$stage" else "$category:$stage:$clean"
    }
}
