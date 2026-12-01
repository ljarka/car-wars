package io.carwars.nearby

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Bitmap
import android.graphics.ImageFormat
import android.graphics.Matrix
import android.graphics.Rect
import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraDevice
import android.hardware.camera2.CameraManager
import android.hardware.camera2.CameraMetadata
import android.hardware.camera2.CaptureRequest
import android.hardware.camera2.CaptureResult
import android.hardware.camera2.TotalCaptureResult
import android.media.Image
import android.media.ImageReader
import android.os.Handler
import android.os.HandlerThread
import android.os.SystemClock
import android.util.Log
import android.util.Size
import java.io.ByteArrayOutputStream
import java.util.concurrent.atomic.AtomicReference

/**
 * Low-overhead front-camera capture using Android Camera2 + hardware face detection (ADR 0020).
 * Captures a small YUV_420_888 stream, tracks the primary face with [FaceCropTracker], crops &
 * rotates a 128×128 selfie square, and emits JPEG bytes on a background thread at `targetFps`.
 */
internal class FaceCamController(
    private val context: Context,
    private val displayRotationProvider: () -> Int,
    private val onFrame: (ByteArray) -> Unit,
) {
    private val tracker = FaceCropTracker()
    private val latestFace = AtomicReference<FaceRect?>(null)
    private val activeArray = AtomicReference<Rect?>(null)

    @Volatile private var targetFps: Int = DEFAULT_FPS
    @Volatile private var jpegQuality: Int = DEFAULT_QUALITY
    @Volatile private var running: Boolean = false

    private var sensorOrientation: Int = 270
    private var faceDetectMode: Int = CameraMetadata.STATISTICS_FACE_DETECT_MODE_OFF
    private var lastFrameMs: Long = 0L

    private var thread: HandlerThread? = null
    private var handler: Handler? = null
    private var imageReader: ImageReader? = null
    private var cameraDevice: CameraDevice? = null
    private var session: CameraCaptureSession? = null

    fun hasFrontCamera(): Boolean = findFrontCameraId() != null

    fun updateConfig(fps: Int, quality: Int, smoothing: Float) {
        targetFps = fps.coerceIn(1, 30)
        jpegQuality = quality.coerceIn(25, 95)
        tracker.smoothing = smoothing.coerceIn(0.05f, 1.0f)
    }

    @SuppressLint("MissingPermission")
    fun start(fps: Int, quality: Int, smoothing: Float): Boolean {
        if (running) {
            updateConfig(fps, quality, smoothing)
            return true
        }
        val camId = findFrontCameraId() ?: return false
        updateConfig(fps, quality, smoothing)
        tracker.reset()
        latestFace.set(null)

        val manager = context.getSystemService(Context.CAMERA_SERVICE) as? CameraManager ?: return false
        val chars = manager.getCameraCharacteristics(camId)
        sensorOrientation = chars.get(CameraCharacteristics.SENSOR_ORIENTATION) ?: 270
        activeArray.set(chars.get(CameraCharacteristics.SENSOR_INFO_ACTIVE_ARRAY_SIZE))
        val modes = chars.get(CameraCharacteristics.STATISTICS_INFO_AVAILABLE_FACE_DETECT_MODES)
        faceDetectMode = when {
            modes?.contains(CameraMetadata.STATISTICS_FACE_DETECT_MODE_SIMPLE) == true ->
                CameraMetadata.STATISTICS_FACE_DETECT_MODE_SIMPLE
            modes?.contains(CameraMetadata.STATISTICS_FACE_DETECT_MODE_FULL) == true ->
                CameraMetadata.STATISTICS_FACE_DETECT_MODE_FULL
            else -> CameraMetadata.STATISTICS_FACE_DETECT_MODE_OFF
        }
        val size = chooseCaptureSize(chars)

        val bgThread = HandlerThread("CarWarsFaceCam").apply { start() }
        val bgHandler = Handler(bgThread.looper)
        thread = bgThread
        handler = bgHandler
        running = true

        val reader = ImageReader.newInstance(size.width, size.height, ImageFormat.YUV_420_888, 2)
        reader.setOnImageAvailableListener({ r -> processImage(r) }, bgHandler)
        imageReader = reader

        return try {
            manager.openCamera(camId, object : CameraDevice.StateCallback() {
                override fun onOpened(camera: CameraDevice) {
                    if (!running) { camera.close(); return }
                    cameraDevice = camera
                    createSession(camera, reader)
                }
                override fun onDisconnected(camera: CameraDevice) { camera.close(); stop() }
                override fun onError(camera: CameraDevice, error: Int) {
                    Log.w(TAG, "Camera2 open error=$error")
                    camera.close()
                    stop()
                }
            }, bgHandler)
            true
        } catch (e: Exception) {
            Log.w(TAG, "startFaceCam failed: ${e.message}")
            stop()
            false
        }
    }

    fun stop() {
        running = false
        runCatching { session?.close() }; session = null
        runCatching { cameraDevice?.close() }; cameraDevice = null
        runCatching { imageReader?.close() }; imageReader = null
        thread?.quitSafely(); thread = null; handler = null
        latestFace.set(null)
    }

    @Suppress("DEPRECATION")
    private fun createSession(camera: CameraDevice, reader: ImageReader) {
        val h = handler ?: return
        runCatching {
            camera.createCaptureSession(listOf(reader.surface), object : CameraCaptureSession.StateCallback() {
                override fun onConfigured(capSession: CameraCaptureSession) {
                    if (!running) { capSession.close(); return }
                    session = capSession
                    runCatching {
                        val req = camera.createCaptureRequest(CameraDevice.TEMPLATE_PREVIEW).apply {
                            addTarget(reader.surface)
                            set(CaptureRequest.CONTROL_AF_MODE, CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_VIDEO)
                            if (faceDetectMode != CameraMetadata.STATISTICS_FACE_DETECT_MODE_OFF) {
                                set(CaptureRequest.STATISTICS_FACE_DETECT_MODE, faceDetectMode)
                            }
                        }
                        capSession.setRepeatingRequest(req.build(), captureCallback, h)
                    }.onFailure { Log.w(TAG, "setRepeatingRequest failed: ${it.message}"); stop() }
                }
                override fun onConfigureFailed(capSession: CameraCaptureSession) {
                    Log.w(TAG, "Camera2 session configure failed"); stop()
                }
            }, h)
        }.onFailure { Log.w(TAG, "createCaptureSession failed: ${it.message}"); stop() }
    }

    private val captureCallback = object : CameraCaptureSession.CaptureCallback() {
        override fun onCaptureCompleted(
            session: CameraCaptureSession,
            request: CaptureRequest,
            result: TotalCaptureResult,
        ) {
            val array = activeArray.get() ?: return
            if (array.width() <= 0 || array.height() <= 0) return
            val faces = result.get(CaptureResult.STATISTICS_FACES)
            if (faces.isNullOrEmpty()) {
                latestFace.set(null)
                return
            }
            val rects = faces.mapNotNull { face ->
                val b = face.bounds ?: return@mapNotNull null
                FaceRect(
                    left = (b.left - array.left).toFloat() / array.width(),
                    top = (b.top - array.top).toFloat() / array.height(),
                    right = (b.right - array.left).toFloat() / array.width(),
                    bottom = (b.bottom - array.top).toFloat() / array.height(),
                )
            }
            latestFace.set(FaceCropTracker.pickPrimaryFace(rects))
        }
    }

    private fun processImage(reader: ImageReader) {
        val image = try { reader.acquireLatestImage() } catch (_: Exception) { null } ?: return
        try {
            if (!running) return
            val now = SystemClock.elapsedRealtime()
            val minIntervalMs = 1000L / targetFps.coerceAtLeast(1)
            if (now - lastFrameMs < minIntervalMs) return
            lastFrameMs = now

            val crop = tracker.update(latestFace.get(), image.width, image.height)
            val bitmap = yuvCropToBitmap(image, crop, OUTPUT_SIZE)
            val rotDeg = FaceCropTracker.computeUprightRotationDeg(
                sensorOrientation,
                displayRotationProvider().coerceAtLeast(0),
                isFrontCamera = true,
            )
            val oriented = rotateAndMirror(bitmap, rotDeg)
            if (oriented !== bitmap) bitmap.recycle()

            val out = ByteArrayOutputStream(4096)
            oriented.compress(Bitmap.CompressFormat.JPEG, jpegQuality, out)
            oriented.recycle()
            onFrame(out.toByteArray())
        } catch (e: Exception) {
            Log.w(TAG, "processImage failed: ${e.message}")
        } finally {
            image.close()
        }
    }

    private fun findFrontCameraId(): String? {
        val manager = context.getSystemService(Context.CAMERA_SERVICE) as? CameraManager ?: return null
        return try {
            manager.cameraIdList.firstOrNull { id ->
                manager.getCameraCharacteristics(id)
                    .get(CameraCharacteristics.LENS_FACING) == CameraCharacteristics.LENS_FACING_FRONT
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun chooseCaptureSize(chars: CameraCharacteristics): Size {
        val map = chars.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP)
        val sizes = map?.getOutputSizes(ImageFormat.YUV_420_888) ?: return Size(320, 240)
        return sizes
            .filter { it.width >= 240 && it.height >= 180 }
            .minByOrNull { it.width * it.height }
            ?: sizes.minByOrNull { it.width * it.height }
            ?: Size(320, 240)
    }

    private fun yuvCropToBitmap(image: Image, crop: PixelSquare, outSize: Int): Bitmap {
        val yPlane = image.planes[0]
        val uPlane = image.planes[1]
        val vPlane = image.planes[2]
        val yBuf = yPlane.buffer
        val uBuf = uPlane.buffer
        val vBuf = vPlane.buffer
        val yRowStride = yPlane.rowStride
        val yPixStride = yPlane.pixelStride
        val uvRowStride = uPlane.rowStride
        val uvPixStride = uPlane.pixelStride

        val pixels = IntArray(outSize * outSize)
        val scale = crop.size.toFloat() / outSize.toFloat()
        for (oy in 0 until outSize) {
            val sy = (crop.top + (oy * scale).toInt()).coerceIn(0, image.height - 1)
            val uvRow = (sy shr 1) * uvRowStride
            val yRow = sy * yRowStride
            val rowOff = oy * outSize
            for (ox in 0 until outSize) {
                val sx = (crop.left + (ox * scale).toInt()).coerceIn(0, image.width - 1)
                val yVal = (yBuf.get(yRow + sx * yPixStride).toInt() and 0xFF)
                val uvIdx = uvRow + (sx shr 1) * uvPixStride
                val uVal = (uBuf.get(uvIdx).toInt() and 0xFF) - 128
                val vVal = (vBuf.get(uvIdx).toInt() and 0xFF) - 128
                val r = (yVal + (1.370705f * vVal).toInt()).coerceIn(0, 255)
                val g = (yVal - (0.337633f * uVal).toInt() - (0.698001f * vVal).toInt()).coerceIn(0, 255)
                val b = (yVal + (1.732446f * uVal).toInt()).coerceIn(0, 255)
                pixels[rowOff + ox] = (0xFF shl 24) or (r shl 16) or (g shl 8) or b
            }
        }
        return Bitmap.createBitmap(pixels, outSize, outSize, Bitmap.Config.ARGB_8888)
    }

    private fun rotateAndMirror(src: Bitmap, rotDeg: Int): Bitmap {
        val m = Matrix()
        if (rotDeg != 0) m.postRotate(rotDeg.toFloat())
        m.postScale(-1f, 1f) // natural selfie mirror
        return Bitmap.createBitmap(src, 0, 0, src.width, src.height, m, false)
    }

    companion object {
        const val OUTPUT_SIZE = 128
        const val DEFAULT_FPS = 15
        const val DEFAULT_QUALITY = 60
        private const val TAG = "CarWarsFaceCam"
    }
}
