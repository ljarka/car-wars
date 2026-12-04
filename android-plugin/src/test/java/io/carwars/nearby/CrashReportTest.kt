package io.carwars.nearby

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.io.TempDir
import java.io.File

class CrashReportTest {
    @Test
    fun formatCarriesThreadTypeMessageAndStack() {
        val error = IllegalStateException("nearby boom")
        val text = CrashReport.format("main", error, "TestDevice (Android 15, SDK 35)", "1.2.3")
        assertTrue(text.contains("- thread: main"))
        assertTrue(text.contains("- device: TestDevice (Android 15, SDK 35)"))
        assertTrue(text.contains("- plugin: 1.2.3"))
        assertTrue(text.contains("- type: java.lang.IllegalStateException"))
        assertTrue(text.contains("- message: nearby boom"))
        assertTrue(text.contains("java.lang.IllegalStateException: nearby boom"))
        assertTrue(text.contains("at io.carwars.nearby.CrashReportTest"))
        assertTrue(text.trimEnd().endsWith("```"))
    }

    @Test
    fun formatHandlesNullMessage() {
        val text = CrashReport.format("render", RuntimeException(), "dev", "0.0.0")
        assertTrue(text.contains("- message: "))
        assertTrue(text.contains("- type: java.lang.RuntimeException"))
    }

    @Test
    fun rotateKeepsNewestTwenty(@TempDir dir: File) {
        for (i in 1..25) {
            File(dir, "crash_${1000L + i}.txt").writeText("c$i")
        }
        File(dir, "report_9999.md").writeText("keep me")
        CrashReport.rotate(dir)
        val crashes = dir.listFiles { f -> f.name.startsWith("crash_") }!!.sortedBy { it.name }
        assertEquals(CrashReport.KEEP, crashes.size)
        assertEquals("crash_1006.txt", crashes.first().name)
        assertEquals("crash_1025.txt", crashes.last().name)
        assertTrue(File(dir, "report_9999.md").exists())
    }
}
