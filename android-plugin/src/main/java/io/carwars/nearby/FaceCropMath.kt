package io.carwars.nearby

import kotlin.math.max
import kotlin.math.min

/** Normalized `[0, 1]` rectangle in camera sensor coordinates. */
data class FaceRect(val left: Float, val top: Float, val right: Float, val bottom: Float) {
    val width: Float get() = (right - left).coerceAtLeast(0f)
    val height: Float get() = (bottom - top).coerceAtLeast(0f)
    val centerX: Float get() = (left + right) * 0.5f
    val centerY: Float get() = (top + bottom) * 0.5f
    val area: Float get() = width * height
}

/**
 * Pure face-centered square crop tracker with exponential smoothing and graceful fallback when
 * no face is detected (ADR 0020). All coordinates are normalized `[0, 1]` in image space.
 */
class FaceCropTracker(
    var smoothing: Float = DEFAULT_SMOOTHING,
    private val paddingScale: Float = DEFAULT_PADDING_SCALE,
    private val holdFrames: Int = DEFAULT_HOLD_FRAMES,
) {
    private var cx: Float = 0.5f
    private var cy: Float = 0.5f
    private var size: Float = DEFAULT_FALLBACK_SIZE
    private var initialized: Boolean = false
    private var missingFrames: Int = 0

    fun reset() {
        cx = 0.5f
        cy = 0.5f
        size = DEFAULT_FALLBACK_SIZE
        initialized = false
        missingFrames = 0
    }

    /**
     * Updates the tracker with the primary detected face (or `null` when no face is visible) and
     * returns the smoothed square crop in pixel coordinates inside `imageWidth × imageHeight`.
     */
    fun update(face: FaceRect?, imageWidth: Int, imageHeight: Int): PixelSquare {
        require(imageWidth > 0 && imageHeight > 0) { "image dimensions must be positive" }
        val minDim = min(imageWidth, imageHeight).toFloat()
        val alpha = smoothing.coerceIn(0.05f, 1.0f)

        var targetCx = cx
        var targetCy = cy
        var targetSize = size
        var shouldBlend = true

        if (face != null && face.width > 0.01f && face.height > 0.01f) {
            missingFrames = 0
            val faceWpx = face.width * imageWidth
            val faceHpx = face.height * imageHeight
            val desiredPx = (max(faceWpx, faceHpx) * paddingScale).coerceIn(minDim * 0.25f, minDim)
            targetSize = (desiredPx / minDim).coerceIn(0.25f, 1.0f)
            targetCx = face.centerX.coerceIn(0f, 1f)
            targetCy = face.centerY.coerceIn(0f, 1f)
        } else {
            missingFrames++
            if (missingFrames <= holdFrames && initialized) {
                shouldBlend = false
            } else {
                targetCx = 0.5f
                targetCy = 0.5f
                targetSize = DEFAULT_FALLBACK_SIZE
            }
        }

        if (!initialized) {
            cx = targetCx
            cy = targetCy
            size = targetSize
            initialized = true
        } else if (shouldBlend) {
            cx += (targetCx - cx) * alpha
            cy += (targetCy - cy) * alpha
            size += (targetSize - size) * alpha
        }

        val sidePx = (size * minDim).toInt().coerceIn(1, min(imageWidth, imageHeight))
        val half = sidePx / 2
        val leftPx = ((cx * imageWidth).toInt() - half).coerceIn(0, imageWidth - sidePx)
        val topPx = ((cy * imageHeight).toInt() - half).coerceIn(0, imageHeight - sidePx)
        return PixelSquare(leftPx, topPx, sidePx)
    }

    companion object {
        const val DEFAULT_SMOOTHING = 0.25f
        const val DEFAULT_PADDING_SCALE = 1.65f
        const val DEFAULT_HOLD_FRAMES = 20
        const val DEFAULT_FALLBACK_SIZE = 0.78f

        /** Picks the largest face by area, or `null` if empty. */
        fun pickPrimaryFace(faces: List<FaceRect>): FaceRect? = faces.maxByOrNull { it.area }

        /**
         * Clockwise rotation (0, 90, 180, 270) to turn a raw camera buffer upright for the given
         * `Surface.ROTATION_*` display rotation (0..3).
         */
        fun computeUprightRotationDeg(
            sensorOrientationDeg: Int,
            displayRotationSurface: Int,
            isFrontCamera: Boolean,
        ): Int {
            val displayDeg = (displayRotationSurface and 3) * 90
            val raw = if (isFrontCamera) {
                (sensorOrientationDeg + displayDeg) % 360
            } else {
                (sensorOrientationDeg - displayDeg + 360) % 360
            }
            return ((raw % 360) + 360) % 360
        }
    }
}

data class PixelSquare(val left: Int, val top: Int, val size: Int)
