package io.carwars.nearby

import com.google.zxing.BarcodeFormat
import com.google.zxing.qrcode.QRCodeWriter
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Test

class QrDecoderTest {

    @Test
    fun `decodes carwars library share URI from luminance frame`() {
        val payload = "carwars://library?u=https%3A%2F%2Fcars.example.com%2Fcatalog.json&k=" +
            "a1b2c3d4e5f6g7h8i9j0k1l2m3n4o5p6q7r8s9t0u1v2w3x4y5z6"
        val bitMatrix = QRCodeWriter().encode(payload, BarcodeFormat.QR_CODE, 320, 320)
        val w = bitMatrix.width
        val h = bitMatrix.height
        val luma = ByteArray(w * h) { idx ->
            val x = idx % w
            val y = idx / w
            if (bitMatrix[x, y]) 0 else 0xFF.toByte()
        }
        assertEquals(payload, QrDecoder.decodeLuminance(luma, w, h))
    }

    @Test
    fun `returns null for blank or invalid frames`() {
        assertNull(QrDecoder.decodeLuminance(ByteArray(64 * 64) { 0xFF.toByte() }, 64, 64))
        assertNull(QrDecoder.decodeLuminance(ByteArray(10), 64, 64))
        assertNull(QrDecoder.decodeLuminance(ByteArray(0), 0, 0))
    }
}
