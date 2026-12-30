package com.memorycore.castlemobile

import android.content.Context
import android.media.AudioAttributes
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * One tremble the member asked for and waits for with closed eyes. It is sent as an alarm, because a plain one counts
 * as touch feedback, which many phones have switched off.
 */
class TrembleChannel(context: Context, messenger: BinaryMessenger) {
    private val vibrator: Vibrator =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            context.getSystemService(VibratorManager::class.java).defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        }

    init {
        MethodChannel(messenger, "castle/tremble").setMethodCallHandler { call, result ->
            if (call.method != "once") {
                result.notImplemented()
            } else {
                tremble()
                result.success(null)
            }
        }
    }

    private fun tremble() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            vibrator.vibrate(
                VibrationEffect.createOneShot(LENGTH_MS, VibrationEffect.DEFAULT_AMPLITUDE),
                VibrationAttributes.createForUsage(VibrationAttributes.USAGE_ALARM),
            )
            return
        }
        val alarm = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            @Suppress("DEPRECATION")
            vibrator.vibrate(VibrationEffect.createOneShot(LENGTH_MS, VibrationEffect.DEFAULT_AMPLITUDE), alarm)
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(LENGTH_MS, alarm)
        }
    }

    private companion object {
        const val LENGTH_MS = 450L
    }
}
