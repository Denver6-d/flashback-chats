package io.github.denver6d.flashback

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Receives a chat export shared from another app (WhatsApp → Export chat →
 * Flashback).
 *
 * The shared stream is copied into the app's own cache, under
 * `cache/shared_import/`, and its path is handed to Dart, which treats it
 * exactly like a picked file: inspect, then delete the copy. Nothing is read
 * here except the bytes being copied. No permission is needed: the sending
 * app grants temporary read access to the URI it shares.
 *
 * Leftover copies are removed whenever the app starts without a share and
 * before every new copy.
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null

    /** A share that arrived before Dart asked for it. */
    private var pending: Map<String, Any?>? = null
    private var dartReady = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        channel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "takeInitial" -> {
                    dartReady = true
                    result.success(pending)
                    pending = null
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // A recreated activity (rotation, process restore) must not import the
        // same share twice.
        if (savedInstanceState == null && isShare(intent)) {
            receive(intent)
        } else if (savedInstanceState == null) {
            Thread { clearImports() }.start()
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (isShare(intent)) receive(intent)
    }

    private fun isShare(intent: Intent?): Boolean = intent?.action == Intent.ACTION_SEND

    private fun receive(intent: Intent) {
        val uri = streamOf(intent)
        val mime = intent.type
        Thread {
            val message = try {
                clearImports()
                if (uri == null) mapOf("error" to "noFile") else copy(uri, mime)
            } catch (e: Exception) {
                // Only the kind of failure is passed on, never content.
                mapOf("error" to e.javaClass.simpleName)
            }
            runOnUiThread { deliver(message) }
        }.start()
    }

    private fun deliver(message: Map<String, Any?>) {
        val ch = channel
        if (dartReady && ch != null) {
            ch.invokeMethod("incoming", message)
        } else {
            pending = message
        }
    }

    @Suppress("DEPRECATION")
    private fun streamOf(intent: Intent): Uri? {
        val extra: Uri? = if (Build.VERSION.SDK_INT >= 33) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            intent.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri
        }
        if (extra != null) return extra
        val clip = intent.clipData
        return if (clip != null && clip.itemCount > 0) clip.getItemAt(0).uri else null
    }

    private fun importDir(): File = File(cacheDir, "shared_import")

    private fun clearImports() {
        importDir().deleteRecursively()
    }

    private fun copy(uri: Uri, mime: String?): Map<String, Any?> {
        val name = safeName(displayName(uri), mime)
        val dir = File(importDir(), System.currentTimeMillis().toString())
        dir.mkdirs()
        val target = File(dir, name)
        val input = contentResolver.openInputStream(uri)
            ?: return mapOf("error" to "noStream")
        input.use { from -> target.outputStream().use { to -> from.copyTo(to) } }
        return mapOf("path" to target.absolutePath, "name" to name)
    }

    private fun displayName(uri: Uri): String? = try {
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { c -> if (c.moveToFirst()) c.getString(0) else null }
    } catch (e: Exception) {
        null
    }

    /** The last path segment only, without characters a file name cannot hold. */
    private fun safeName(name: String?, mime: String?): String {
        val base = name?.substringAfterLast('/')?.replace(Regex("[\\\\:*?\"<>|\\u0000]"), "_")
        if (!base.isNullOrBlank() && base != "." && base != "..") return base
        return if (mime == "text/plain") "shared.txt" else "shared.zip"
    }

    companion object {
        const val CHANNEL = "io.github.denver6d.flashback/share"
    }
}
