package io.carwars.nearby

import org.godotengine.godot.plugin.SignalInfo

/** Signal and permission-request constants shared by [CarWarsNearbyPlugin]. */
internal object PluginSignals {
    const val PLUGIN_NAME = "CarWarsNearby"
    const val PLUGIN_VERSION = "0.5.0"
    const val TAG = "CarWarsNearby"

    const val REQ_CAMERA_PERMISSION = 4201
    const val REQ_WIRELESS_PERMISSIONS = 4202
    const val REQ_QR_CAMERA_PERMISSION = 4203

    const val CAMERA_PERMISSION = "camera_permission_result"
    const val FACE_CAM_FRAME = "face_cam_frame"
    const val PERMISSIONS_RESULT = "permissions_result"
    const val HOST_FOUND = "host_found"
    const val HOST_LOST = "host_lost"
    const val PEER_CONNECTED = "peer_connected"
    const val PEER_DISCONNECTED = "peer_disconnected"
    const val PACKET_RECEIVED = "packet_received"
    const val BANDWIDTH_CHANGED = "bandwidth_changed"
    const val CONNECTION_ERROR = "connection_error"
    const val APP_RESUMED = "app_resumed"
    const val QR_SCANNED = "qr_scanned"
    const val QR_SCAN_CANCELLED = "qr_scan_cancelled"
    const val QR_SCAN_ERROR = "qr_scan_error"

    fun all(): Set<SignalInfo> = setOf(
        SignalInfo(CAMERA_PERMISSION, java.lang.Boolean::class.java),
        SignalInfo(FACE_CAM_FRAME, ByteArray::class.java),
        SignalInfo(PERMISSIONS_RESULT, java.lang.Boolean::class.java),
        SignalInfo(HOST_FOUND, String::class.java, String::class.java),
        SignalInfo(HOST_LOST, String::class.java),
        SignalInfo(PEER_CONNECTED, String::class.java, String::class.java),
        SignalInfo(PEER_DISCONNECTED, String::class.java),
        SignalInfo(PACKET_RECEIVED, ByteArray::class.java),
        SignalInfo(BANDWIDTH_CHANGED, java.lang.Integer::class.java),
        SignalInfo(CONNECTION_ERROR, String::class.java),
        SignalInfo(APP_RESUMED),
        SignalInfo(QR_SCANNED, String::class.java),
        SignalInfo(QR_SCAN_CANCELLED),
        SignalInfo(QR_SCAN_ERROR, String::class.java),
    )
}
