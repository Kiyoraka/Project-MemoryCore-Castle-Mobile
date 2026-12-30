package com.memorycore.castlemobile

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Opens a web address outside the app: the browser, or Google Maps when it is there. */
class LinkChannel(activity: Activity, messenger: BinaryMessenger) {
    init {
        MethodChannel(messenger, "castle/links").setMethodCallHandler { call, result ->
            val uri = Uri.parse(call.argument<String>("url").orEmpty())
            if (call.method != "open") {
                result.notImplemented()
            } else if (uri.scheme != "https") {
                result.success(false)
            } else {
                try {
                    activity.startActivity(Intent(Intent.ACTION_VIEW, uri))
                    result.success(true)
                } catch (e: ActivityNotFoundException) {
                    result.success(false)
                }
            }
        }
    }
}
