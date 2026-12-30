package com.memorycore.castlemobile

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import java.io.File

class MainActivity : FlutterActivity() {
    private lateinit var bells: BellChannel
    private lateinit var files: FileChannel
    private lateinit var lock: LockChannel
    private var player: PlayerChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        forgetWebView()
        super.configureFlutterEngine(flutterEngine)
        bells = BellChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        bells.opened(intent)
        files = FileChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        lock = LockChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        player = PlayerChannel(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        VaultChannel(flutterEngine.dartExecutor.binaryMessenger)
        LinkChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        TrembleChannel(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (lock.answered(requestCode, resultCode)) return
        if (!files.answered(requestCode, resultCode, data)) super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onDestroy() {
        player?.end(false)
        super.onDestroy()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        bells.opened(intent)
    }

    /**
     * Google's map page puts the member's key in the addresses it loads, and the web view would keep those in its
     * cache as plain words. Beside it, in a folder of its own, stand the cookies and what the page stored. The app
     * clears them when the map is left; this is for a time it was ended before it could.
     * Only once, before any web view of this process is made.
     */
    private fun forgetWebView() {
        if (webViewForgotten) return
        webViewForgotten = true
        File(cacheDir, "WebView").deleteRecursively()
        File(dataDir, "app_webview").deleteRecursively()
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        bells.answered(requestCode, grantResults)
    }

    private companion object {
        var webViewForgotten = false
    }
}
