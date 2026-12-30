package com.memorycore.castlemobile

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

/** Plays one spoken line at a time. The answer to `play` comes when it ends: true at its end, false when it was stopped. */
class PlayerChannel(private val context: Context, messenger: BinaryMessenger) {
    private val audio = context.getSystemService(AudioManager::class.java)
    private val speech = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()
    private var player: MediaPlayer? = null
    private var waiting: MethodChannel.Result? = null
    private var focus: AudioFocusRequest? = null

    /** A call, or another app that must be heard, ends her line. */
    private val onFocus = AudioManager.OnAudioFocusChangeListener {
        if (it == AudioManager.AUDIOFOCUS_LOSS || it == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) end(false)
    }

    init {
        MethodChannel(messenger, "castle/player").setMethodCallHandler { call, result ->
            when (call.method) {
                "folder" -> result.success(File(context.cacheDir, "voice").apply { mkdirs() }.path)
                "play" -> play(call.argument<String>("source")!!, result)
                "stop" -> {
                    end(false)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun play(source: String, result: MethodChannel.Result) {
        end(false)
        val next = MediaPlayer()
        player = next
        waiting = result
        try {
            next.setAudioAttributes(speech)
            next.setDataSource(source)
            next.setOnPreparedListener { if (player === it && takeFocus()) it.start() else if (player === it) end(false) }
            next.setOnCompletionListener { if (player === it) end(true) }
            next.setOnErrorListener { it, _, _ ->
                if (player === it) fail()
                true
            }
            next.prepareAsync()
        } catch (e: IOException) {
            fail()
        } catch (e: IllegalArgumentException) {
            fail()
        }
    }

    fun end(whole: Boolean) = finish { it.success(whole) }

    private fun fail() = finish { it.error("player", "This sound could not be played.", null) }

    private fun finish(answer: (MethodChannel.Result) -> Unit) {
        val result = waiting
        waiting = null
        player?.release()
        player = null
        dropFocus()
        result?.let(answer)
    }

    private fun takeFocus(): Boolean {
        val granted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                .setAudioAttributes(speech).setOnAudioFocusChangeListener(onFocus).build()
            focus = request
            audio.requestAudioFocus(request)
        } else {
            @Suppress("DEPRECATION")
            audio.requestAudioFocus(onFocus, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
        }
        return granted == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
    }

    private fun dropFocus() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focus?.let { audio.abandonAudioFocusRequest(it) }
            focus = null
        } else {
            @Suppress("DEPRECATION")
            audio.abandonAudioFocus(onFocus)
        }
    }
}
