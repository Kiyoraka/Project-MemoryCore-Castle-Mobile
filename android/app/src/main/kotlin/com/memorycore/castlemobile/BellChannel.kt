package com.memorycore.castlemobile

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** The app's side of the reminders: it hands over what must ring and takes back what was answered. */
class BellChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private var asking: MethodChannel.Result? = null
    private var openToday = false

    init {
        MethodChannel(messenger, "castle/bells").setMethodCallHandler(::handle)
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "sync" -> {
                val bells = call.argument<List<Map<String, Any>>>("bells").orEmpty().map {
                    Bell((it["id"] as Number).toInt(), it["uid"] as String, it["words"] as String, it["at"] as String)
                }
                val open = call.argument<List<Number>>("open").orEmpty().map { it.toInt() }.toSet()
                Bells.sync(activity, bells, open)
                result.success(null)
            }
            "takeAnswers" -> result.success(Bells.takeAnswers(activity))
            "takeOpened" -> {
                result.success(openToday)
                openToday = false
            }
            "status" -> result.success(
                mapOf(
                    "allowed" to activity.getSystemService(NotificationManager::class.java).areNotificationsEnabled(),
                    "exact" to Bells.canBeExact(activity),
                ),
            )
            "ask" -> ask(result)
            "openSettings" -> {
                activity.startActivity(notificationSettings())
                result.success(null)
            }
            "openExactSettings" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    activity.startActivity(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, packageUri()))
                }
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun ask(result: MethodChannel.Result) {
        val permission = Manifest.permission.POST_NOTIFICATIONS
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            activity.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED
        ) {
            result.success(activity.getSystemService(NotificationManager::class.java).areNotificationsEnabled())
            return
        }
        asking?.success(false)
        asking = result
        activity.requestPermissions(arrayOf(permission), ASK)
    }

    fun answered(requestCode: Int, grants: IntArray) {
        if (requestCode != ASK) return
        asking?.success(grants.firstOrNull() == PackageManager.PERMISSION_GRANTED)
        asking = null
    }

    fun opened(intent: Intent?) {
        if (intent?.action == Bells.ACTION_OPEN) openToday = true
    }

    private fun packageUri() = Uri.fromParts("package", activity.packageName, null)

    private fun notificationSettings() =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, packageUri())
        }

    private companion object {
        const val ASK = 4101
    }
}
