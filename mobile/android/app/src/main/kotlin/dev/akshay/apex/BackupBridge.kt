package dev.akshay.apex

import android.app.Activity
import android.content.Intent
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

/** Uses Android's file picker; no broad storage access, no server. */
internal class BackupBridge(private val activity: MainActivity, messenger: BinaryMessenger) {
    private val executor = Executors.newSingleThreadExecutor()
    private var pending: Pending? = null
    private var writing = false

    private class Pending(val export: Boolean, val password: CharArray,
                          val snapshot: String?, val result: MethodChannel.Result)

    init {
        MethodChannel(messenger, "dev.akshay.apex/backup").setMethodCallHandler { call, result ->
            if (call.method != "export" && call.method != "import") {
                result.notImplemented()
            } else if (Build.VERSION.SDK_INT < 26) {
                result.error("unsupported", "Encrypted backup requires Android 8 or later", null)
            } else if (pending != null || writing) {
                result.error("busy", "Another backup operation is running", null)
            } else {
                val password = call.argument<String>("password")
                val export = call.method == "export"
                val snapshot = if (export) call.argument<String>("snapshot") else null
                if (password == null || password.length < 12 || password.length > 256 ||
                    (export && (snapshot == null || snapshot.length > BackupCipher.MAX_PLAINTEXT))) {
                    result.error("invalid", "Invalid backup input", null)
                } else {
                    val request = Pending(export, password.toCharArray(), snapshot, result)
                    pending = request
                    try {
                        val intent = Intent(if (export) Intent.ACTION_CREATE_DOCUMENT else Intent.ACTION_OPEN_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE)
                            .setType(if (export) "application/octet-stream" else "*/*")
                        if (export) intent.putExtra(Intent.EXTRA_TITLE, call.argument<String>("filename") ?: "APEX.apex")
                        activity.startActivityForResult(intent, REQUEST)
                    } catch (e: Exception) {
                        pending = null
                        request.password.fill('\u0000')
                        result.error("picker", "Could not open the Android file picker", null)
                    }
                }
            }
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != REQUEST) return
        val job = pending ?: return
        pending = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            job.password.fill('\u0000')
            job.result.success(null)
            return
        }
        writing = true
        executor.execute {
            try {
                val resolver = activity.contentResolver
                val value: Any = if (job.export) {
                    val plain = job.snapshot!!.toByteArray(Charsets.UTF_8)
                    val packed = try { BackupCipher.encrypt(plain, job.password) }
                                 finally { plain.fill(0) }
                    resolver.openOutputStream(uri, "w")?.use { it.write(packed); it.flush() }
                        ?: throw IllegalStateException("Output unavailable")
                    true
                } else {
                    val packed = resolver.openInputStream(uri)?.use { input ->
                        val buffer = ByteArray(8192)
                        val output = ByteArrayOutputStream()
                        while (true) {
                            val n = input.read(buffer)
                            if (n < 0) break
                            if (output.size() + n > BackupCipher.MAX_FILE)
                                throw IllegalArgumentException("Backup too large")
                            output.write(buffer, 0, n)
                        }
                        output.toByteArray()
                    } ?: throw IllegalStateException("Input unavailable")
                    val plain = BackupCipher.decrypt(packed, job.password)
                    try { String(plain, Charsets.UTF_8) } finally { plain.fill(0) }
                }
                activity.runOnUiThread {
                    writing = false
                    job.result.success(value)
                }
            } catch (e: Exception) {
                activity.runOnUiThread {
                    writing = false
                    job.result.error("backup", if (job.export) "Could not write backup file"
                        else "Wrong password, damaged or unsupported backup, or file unavailable", null)
                }
            } finally {
                job.password.fill('\u0000')
            }
        }
    }

    companion object { private const val REQUEST = 4281 }
}
