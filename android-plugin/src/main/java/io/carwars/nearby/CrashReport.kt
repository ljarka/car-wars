package io.carwars.nearby

import android.content.Context
import android.os.Build
import android.os.Process
import android.util.Log
import java.io.File
import java.io.PrintWriter
import java.io.StringWriter
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.system.exitProcess

/**
 * Hard-crash evidence (ADR 0007 extension): an uncaught Java/Kotlin exception is written to the
 * pullable app-specific `bug_reports/` dir BEFORE the process dies, so `scripts/pull-crash-report.sh`
 * and the next session's `COPY FOR AI` can carry it. Native engine crashes still need tombstones
 * (`adb bugreport` / rooted emulator). The previous handler is always chained, so the app still
 * dies exactly as it would have.
 */
internal object CrashReport {
    const val DIR_NAME: String = "bug_reports"
    const val KEEP: Int = 20
    private const val TAG: String = "CarWarsNearby"

    fun deviceInfo(): String =
        "${Build.MANUFACTURER} ${Build.MODEL} (Android ${Build.VERSION.RELEASE}, SDK ${Build.VERSION.SDK_INT})"

    /** Pure formatter (JUnit-testable): header + full stack trace in a fenced block. */
    fun format(threadName: String, error: Throwable, device: String, pluginVersion: String): String {
        val sw = StringWriter()
        error.printStackTrace(PrintWriter(sw))
        val time = SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US).format(Date())
        return buildString {
            appendLine("# Car Wars crash report")
            appendLine("- time: $time")
            appendLine("- thread: $threadName")
            appendLine("- device: $device")
            appendLine("- plugin: $pluginVersion")
            appendLine("- type: ${error.javaClass.name}")
            appendLine("- message: ${error.message ?: ""}")
            appendLine()
            appendLine("```")
            appendLine(sw.toString().trimEnd())
            appendLine("```")
        }
    }

    fun install(context: Context, pluginVersion: String) {
        val dir = File(context.getExternalFilesDir(null) ?: context.filesDir, DIR_NAME)
        val previous = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, error ->
            runCatching {
                dir.mkdirs()
                val file = File(dir, "crash_${System.currentTimeMillis()}.txt")
                file.writeText(format(thread.name, error, deviceInfo(), pluginVersion))
                rotate(dir)
                Log.e(TAG, "crash report written: ${file.absolutePath}")
            }
            if (previous != null) {
                previous.uncaughtException(thread, error)
            } else {
                Process.killProcess(Process.myPid())
                exitProcess(10)
            }
        }
    }

    /** Keeps the newest [KEEP] crash files (same rotation idea as the DBG reports). */
    fun rotate(dir: File) {
        val crashes = dir.listFiles { f -> f.name.startsWith("crash_") && f.name.endsWith(".txt") }
            ?.sortedBy { it.name } ?: return
        if (crashes.size > KEEP) {
            crashes.take(crashes.size - KEEP).forEach { it.delete() }
        }
    }
}
