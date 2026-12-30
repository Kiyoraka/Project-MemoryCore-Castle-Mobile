package com.memorycore.castlemobile

import android.app.Activity
import android.app.KeyguardManager
import android.hardware.biometrics.BiometricManager.Authenticators.BIOMETRIC_WEAK
import android.hardware.biometrics.BiometricManager.Authenticators.DEVICE_CREDENTIAL
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.CancellationSignal
import android.view.WindowManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** The app's own lock, opened by whatever opens the phone: a thumbprint, a face, or its PIN. The app never sees which. */
class LockChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val keyguard = activity.getSystemService(KeyguardManager::class.java)
    private var waiting: MethodChannel.Result? = null

    init {
        MethodChannel(messenger, "castle/lock").setMethodCallHandler { call, result ->
            when (call.method) {
                "phoneHasLock" -> result.success(keyguard.isDeviceSecure)
                "ask" -> ask(call.argument<String>("why").orEmpty(), result)
                "hide" -> {
                    hide(call.argument<Boolean>("on") ?: false)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun ask(why: String, result: MethodChannel.Result) {
        answer(false)
        if (!keyguard.isDeviceSecure) return result.success(false)
        waiting = result
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            @Suppress("DEPRECATION")
            activity.startActivityForResult(keyguard.createConfirmDeviceCredentialIntent(why, null), ASK)
            return
        }
        BiometricPrompt.Builder(activity)
            .setTitle(why)
            .setAllowedAuthenticators(BIOMETRIC_WEAK or DEVICE_CREDENTIAL)
            .build()
            .authenticate(
                CancellationSignal(), activity.mainExecutor,
                object : BiometricPrompt.AuthenticationCallback() {
                    override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) = answer(true)

                    // One wrong thumb is not the end: Android goes on asking, and says here only when it has stopped.
                    override fun onAuthenticationError(errorCode: Int, errString: CharSequence) = answer(false)
                },
            )
    }

    /** True when the answer was for this channel. */
    fun answered(requestCode: Int, resultCode: Int): Boolean {
        if (requestCode != ASK) return false
        answer(resultCode == Activity.RESULT_OK)
        return true
    }

    private fun answer(opened: Boolean) {
        val result = waiting
        waiting = null
        result?.success(opened)
    }

    /** Keeps the pages out of the pictures among the recent apps, and a reminder's words off its notification. */
    private fun hide(on: Boolean) {
        Bells.setPrivate(activity, on)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            activity.setRecentsScreenshotEnabled(!on)
        } else if (on) {
            // Before Android 13 the only way also stops the member's own screenshots.
            activity.window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            activity.window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    private companion object {
        const val ASK = 4301
    }
}
