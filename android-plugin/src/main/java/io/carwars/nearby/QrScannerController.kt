package io.carwars.nearby

import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.graphics.ImageFormat
import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraDevice
import android.hardware.camera2.CameraManager
import android.hardware.camera2.CaptureRequest
import android.media.Image
import android.media.ImageReader
import android.os.Handler
import android.os.HandlerThread
import android.os.SystemClock
import android.util.Log
import android.util.Size
import android.view.Surface
import android.view.TextureView

/**
 * Rear-camera QR code scanner controller (Camera2 + [QrDecoder] + [QrScannerOverlay]). Decodes
 * Y-plane frames on a background thread and closes automatically on the first decoded QR code.
 */
internal class QrScannerController(
    private val activityProvider: () -> Activity?,
    private val displayRotationProvider: () -> Int,
    private val onScanned: (String) -> Unit,
    private val onCancelled: () -> Unit,
    private val onError: (String) -> Unit,
) {
    @Volatile private var active = false
    @Volatile private var delivered = false
    private var overlay: QrScannerOverlay? = null
    private var thread: HandlerThread? = null
    private var handler: Handler? = null
    private var imageReader: ImageReader? = null
    private var cameraDevice: CameraDevice? = null
    private var session: CameraCaptureSession? = null
    private var previewSize: Size = Size(960, 540)
    private var lastDecodeMs: Long = 0L

    fun hasCamera(): Boolean = activityProvider()?.let { findCameraId(it) != null } == true

    fun start(): Boolean {
        val act = activityProvider() ?: return false
        if (active) return true
        val camId = findCameraId(act) ?: run { onError("unavailable"); return false }
        active = true
        delivered = false
        val ov = QrScannerOverlay(
            displayRotationProvider = displayRotationProvider,
            onSurfaceReady = { tv, w, h -> openCamera(act, camId, tv, w, h) },
            onSurfaceDestroyed = { stopCamera() },
            onCancelRequested = { cancel() },
        )
        overlay = ov
        act.runOnUiThread {
            if (!active || act.isFinishing) { cancel(); return@runOnUiThread }
            ov.show(act)
        }
        return true
    }

    fun cancel() {
        val wasActive = active
        stopCamera()
        overlay?.dismiss(activityProvider())
        overlay = null
        if (wasActive && !delivered) {
            delivered = true
            onCancelled()
        }
    }

    @SuppressLint("MissingPermission")
    private fun openCamera(act: Activity, camId: String, tv: TextureView, vw: Int, vh: Int) {
        val manager = act.getSystemService(Context.CAMERA_SERVICE) as? CameraManager ?: run {
            fail("unavailable"); return
        }
        val chars = runCatching { manager.getCameraCharacteristics(camId) }.getOrNull() ?: run {
            fail("unavailable"); return
        }
        previewSize = chooseSize(chars)
        act.runOnUiThread { overlay?.updatePreviewSize(previewSize, vw, vh) }

        val bgThread = HandlerThread("CarWarsQrScan").apply { start() }
        val bgHandler = Handler(bgThread.looper)
        thread = bgThread
        handler = bgHandler
        val reader = ImageReader.newInstance(
            previewSize.width, previewSize.height, ImageFormat.YUV_420_888, 2,
        )
        reader.setOnImageAvailableListener({ r -> onImage(r) }, bgHandler)
        imageReader = reader

        runCatching {
            manager.openCamera(camId, object : CameraDevice.StateCallback() {
                override fun onOpened(camera: CameraDevice) {
                    if (!active) { camera.close(); return }
                    cameraDevice = camera
                    startSession(camera, tv, reader)
                }
                override fun onDisconnected(camera: CameraDevice) { camera.close(); cancel() }
                override fun onError(camera: CameraDevice, error: Int) {
                    Log.w(TAG, "QR Camera2 error=$error")
                    camera.close()
                    fail("failed")
                }
            }, bgHandler)
        }.onFailure {
            Log.w(TAG, "openCamera failed: ${it.message}")
            fail("failed")
        }
    }

    @Suppress("DEPRECATION")
    private fun startSession(camera: CameraDevice, tv: TextureView, reader: ImageReader) {
        val st = tv.surfaceTexture ?: run { fail("failed"); return }
        st.setDefaultBufferSize(previewSize.width, previewSize.height)
        val previewSurface = Surface(st)
        val h = handler ?: return
        runCatching {
            camera.createCaptureSession(
                listOf(previewSurface, reader.surface),
                object : CameraCaptureSession.StateCallback() {
                    override fun onConfigured(cap: CameraCaptureSession) {
                        if (!active) { cap.close(); return }
                        session = cap
                        val req = camera.createCaptureRequest(CameraDevice.TEMPLATE_PREVIEW).apply {
                            addTarget(previewSurface)
                            addTarget(reader.surface)
                            set(CaptureRequest.CONTROL_AF_MODE, CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_PICTURE)
                        }
                        runCatching { cap.setRepeatingRequest(req.build(), null, h) }
                            .onFailure { fail("failed") }
                    }
                    override fun onConfigureFailed(cap: CameraCaptureSession) = fail("failed")
                },
                h,
            )
        }.onFailure { fail("failed") }
    }

    private fun onImage(reader: ImageReader) {
        val img = runCatching { reader.acquireLatestImage() }.getOrNull() ?: return
        try {
            if (!active || delivered) return
            val now = SystemClock.elapsedRealtime()
            if (now - lastDecodeMs < DECODE_INTERVAL_MS) return
            lastDecodeMs = now
            val text = QrDecoder.decodeLuminance(extractYPlane(img), img.width, img.height) ?: return
            delivered = true
            stopCamera()
            overlay?.dismiss(activityProvider())
            overlay = null
            onScanned(text)
        } finally {
            img.close()
        }
    }

    private fun extractYPlane(image: Image): ByteArray {
        val w = image.width
        val h = image.height
        val plane = image.planes[0]
        val buf = plane.buffer
        val rowStride = plane.rowStride
        val pixelStride = plane.pixelStride
        val out = ByteArray(w * h)
        if (pixelStride == 1 && rowStride == w) {
            buf.get(out, 0, out.size)
            return out
        }
        val rowBuf = ByteArray(rowStride)
        for (r in 0 until h) {
            buf.position(r * rowStride)
            buf.get(rowBuf, 0, minOf(rowStride, buf.remaining()))
            if (pixelStride == 1) {
                System.arraycopy(rowBuf, 0, out, r * w, w)
            } else {
                for (c in 0 until w) out[r * w + c] = rowBuf[c * pixelStride]
            }
        }
        return out
    }

    private fun fail(reason: String) {
        val wasActive = active
        stopCamera()
        overlay?.dismiss(activityProvider())
        overlay = null
        if (wasActive && !delivered) {
            delivered = true
            onError(reason)
        }
    }

    private fun stopCamera() {
        active = false
        runCatching { session?.close() }; session = null
        runCatching { cameraDevice?.close() }; cameraDevice = null
        runCatching { imageReader?.close() }; imageReader = null
        thread?.quitSafely(); thread = null; handler = null
    }

    private fun findCameraId(ctx: Context): String? {
        val mgr = ctx.getSystemService(Context.CAMERA_SERVICE) as? CameraManager ?: return null
        val ids = runCatching { mgr.cameraIdList }.getOrNull() ?: return null
        return ids.firstOrNull { id ->
            runCatching { mgr.getCameraCharacteristics(id).get(CameraCharacteristics.LENS_FACING) }
                .getOrNull() == CameraCharacteristics.LENS_FACING_BACK
        } ?: ids.firstOrNull()
    }

    private fun chooseSize(chars: CameraCharacteristics): Size {
        val map = chars.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP)
        val sizes = map?.getOutputSizes(ImageFormat.YUV_420_888) ?: return Size(960, 540)
        return sizes.filter { it.width in 640..1280 && it.height >= 480 }
            .minByOrNull { kotlin.math.abs(it.width * it.height - 960 * 540) }
            ?: sizes.minByOrNull { kotlin.math.abs(it.width * it.height - 640 * 480) }
            ?: Size(960, 540)
    }

    companion object {
        private const val TAG = "CarWarsQrScan"
        private const val DECODE_INTERVAL_MS = 120L
    }
}
