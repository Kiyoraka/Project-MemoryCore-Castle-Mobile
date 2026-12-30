package com.memorycore.castlemobile

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import kotlin.concurrent.thread

/** Saves and opens one file through Android's own file picker, so the app needs no storage permission. */
class FileChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private var waiting: MethodChannel.Result? = null
    private var toSave: ByteArray? = null

    init {
        MethodChannel(messenger, "castle/files").setMethodCallHandler(::handle)
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (waiting != null) return result.error("busy", "A file is already being chosen.", null)
        val intent = when (call.method) {
            "save" -> {
                toSave = call.argument<ByteArray>("bytes")
                Intent(Intent.ACTION_CREATE_DOCUMENT).putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
            }
            "open" -> Intent(Intent.ACTION_OPEN_DOCUMENT)
            else -> return result.notImplemented()
        }
        waiting = result
        try {
            @Suppress("DEPRECATION")
            activity.startActivityForResult(
                intent.addCategory(Intent.CATEGORY_OPENABLE).setType(if (call.method == "save") SAVE_TYPE else "*/*"),
                if (call.method == "save") SAVE else OPEN,
            )
        } catch (e: ActivityNotFoundException) {
            finish { it.error("no_picker", "This phone has no file picker.", null) }
        }
    }

    /** True when the answer was for this channel. */
    fun answered(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != SAVE && requestCode != OPEN) return false
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            finish { it.success(null) }
            return true
        }
        val main = Handler(Looper.getMainLooper())
        thread {
            try {
                val answer: Any = if (requestCode == SAVE) write(uri) else read(uri)
                main.post { finish { it.success(answer) } }
            } catch (e: IOException) {
                main.post { finish { it.error("io", "The file could not be read or written.", null) } }
            } catch (e: SecurityException) {
                main.post { finish { it.error("io", "Android did not allow this file.", null) } }
            }
        }
        return true
    }

    private fun write(uri: Uri): Boolean {
        val bytes = toSave ?: throw IOException()
        // "wt" cuts an older, longer file to the new length.
        val out = activity.contentResolver.openOutputStream(uri, "wt") ?: throw IOException()
        out.use { it.write(bytes) }
        return true
    }

    private fun read(uri: Uri): ByteArray {
        val input = activity.contentResolver.openInputStream(uri) ?: throw IOException()
        return input.use {
            val out = java.io.ByteArrayOutputStream()
            val part = ByteArray(64 * 1024)
            while (true) {
                val n = it.read(part)
                if (n < 0) break
                out.write(part, 0, n)
                if (out.size() > MOST) throw IOException()
            }
            out.toByteArray()
        }
    }

    private fun finish(answer: (MethodChannel.Result) -> Unit) {
        val result = waiting ?: return
        waiting = null
        toSave = null
        answer(result)
    }

    private companion object {
        const val SAVE = 4201
        const val OPEN = 4202
        const val SAVE_TYPE = "application/octet-stream"
        const val MOST = 64 * 1024 * 1024
    }
}
