package io.carwars.nearby

import com.google.zxing.BinaryBitmap
import com.google.zxing.DecodeHintType
import com.google.zxing.PlanarYUVLuminanceSource
import com.google.zxing.ReaderException
import com.google.zxing.common.GlobalHistogramBinarizer
import com.google.zxing.common.HybridBinarizer
import com.google.zxing.qrcode.QRCodeReader

/**
 * Pure JVM QR decoder backed by ZXing [QRCodeReader]. Operates directly on camera Y-plane
 * luminance bytes (no RGB conversion needed) and falls back to [GlobalHistogramBinarizer] when
 * [HybridBinarizer] misses bright phone screens.
 */
internal object QrDecoder {

    private val hints: Map<DecodeHintType, Any> = mapOf(
        DecodeHintType.TRY_HARDER to true,
        DecodeHintType.CHARACTER_SET to "UTF-8",
    )

    fun decodeLuminance(yBytes: ByteArray, width: Int, height: Int): String? {
        if (width <= 0 || height <= 0 || yBytes.size < width * height) return null
        val source = PlanarYUVLuminanceSource(
            yBytes, width, height, 0, 0, width, height, false,
        )
        val reader = QRCodeReader()
        return tryDecode(reader, BinaryBitmap(HybridBinarizer(source)))
            ?: tryDecode(reader, BinaryBitmap(GlobalHistogramBinarizer(source)))
    }

    private fun tryDecode(reader: QRCodeReader, bitmap: BinaryBitmap): String? =
        try {
            reader.decode(bitmap, hints).text?.takeIf { it.isNotEmpty() }
        } catch (_: ReaderException) {
            null
        } finally {
            reader.reset()
        }
}
