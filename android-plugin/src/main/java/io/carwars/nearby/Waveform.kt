package io.carwars.nearby

/**
 * Pure validation of haptic waveforms sent from GDScript (`HapticsDirector`, T-005).
 * Kept free of Android types so it is covered by plain JUnit.
 */
object Waveform {
    const val MAX_AMPLITUDE = 255
    const val MAX_TOTAL_MS = 5_000L

    /** Returns null when valid, otherwise a short reason. */
    fun validate(timingsMs: IntArray, amplitudes: IntArray, repeat: Int): String? {
        if (timingsMs.isEmpty()) return "empty waveform"
        if (timingsMs.size != amplitudes.size) return "timings/amplitudes size mismatch"
        if (timingsMs.any { it < 0 }) return "negative timing"
        if (amplitudes.any { it < 0 || it > MAX_AMPLITUDE }) return "amplitude out of 0..255"
        if (repeat < -1 || repeat >= timingsMs.size) return "repeat index out of range"
        if (timingsMs.sumOf { it.toLong() } > MAX_TOTAL_MS) return "waveform longer than 5 s"
        if (timingsMs.all { it == 0 }) return "zero-length waveform"
        return null
    }

    fun toLongTimings(timingsMs: IntArray): LongArray = LongArray(timingsMs.size) { timingsMs[it].toLong() }
}
