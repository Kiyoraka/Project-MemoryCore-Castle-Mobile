package com.memorycore.castlemobile

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Reached by its own alarms and buttons, and by the system after a restart or a change of clock. Not exported. */
class BellReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.data?.lastPathSegment?.toIntOrNull()
        val uid = intent.getStringExtra("uid")
        when (intent.action) {
            Bells.ACTION_RING -> if (id != null) Bells.ring(context, id)
            Bells.ACTION_DONE -> if (id != null && uid != null) Bells.done(context, id, uid)
            Bells.ACTION_LATER ->
                if (id != null && uid != null) Bells.later(context, id, uid, intent.getStringExtra("words").orEmpty())
            else -> Bells.restore(context)
        }
    }
}
