package io.carwars.nearby

import org.junit.jupiter.api.Assertions.assertArrayEquals
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertNotNull
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Test

class WaveformTest {
    @Test
    fun acceptsValidWaveform() {
        assertNull(Waveform.validate(intArrayOf(0, 40, 60), intArrayOf(0, 255, 80), -1))
        assertNull(Waveform.validate(intArrayOf(10, 20), intArrayOf(100, 0), 0))
    }

    @Test
    fun rejectsInvalidWaveforms() {
        assertNotNull(Waveform.validate(intArrayOf(), intArrayOf(), -1))
        assertNotNull(Waveform.validate(intArrayOf(10), intArrayOf(1, 2), -1))
        assertNotNull(Waveform.validate(intArrayOf(-1), intArrayOf(10), -1))
        assertNotNull(Waveform.validate(intArrayOf(10), intArrayOf(256), -1))
        assertNotNull(Waveform.validate(intArrayOf(10), intArrayOf(10), 1))
        assertNotNull(Waveform.validate(intArrayOf(6000), intArrayOf(10), -1))
        assertNotNull(Waveform.validate(intArrayOf(0, 0), intArrayOf(10, 10), -1))
    }

    @Test
    fun convertsTimings() {
        assertArrayEquals(longArrayOf(1L, 2L), Waveform.toLongTimings(intArrayOf(1, 2)))
        assertEquals("CarWarsNearby", CarWarsNearbyPlugin.PLUGIN_NAME)
    }
}
