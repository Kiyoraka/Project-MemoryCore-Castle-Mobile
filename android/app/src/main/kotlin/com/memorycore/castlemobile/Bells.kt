package com.memorycore.castlemobile

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Locale

/** One reminder that must ring. [at] is the clock on the wall, `yyyy-MM-ddTHH:mm`, so it follows the phone's time zone. */
data class Bell(val id: Int, val uid: String, val words: String, val at: String, val later: Boolean = false)

/**
 * Rings the reminders with the app closed. The list is kept in the app's private storage because Android forgets every
 * alarm when the phone restarts; the database stays the truth and hands over a fresh list after each change.
 */
object Bells {
    const val ACTION_RING = "com.memorycore.castlemobile.RING"
    const val ACTION_DONE = "com.memorycore.castlemobile.DONE"
    const val ACTION_LATER = "com.memorycore.castlemobile.LATER"
    const val ACTION_OPEN = "com.memorycore.castlemobile.OPEN_TODAY"
    private const val CHANNEL = "reminders"
    private const val LIST = "list"
    private const val ANSWERS = "answers"
    private const val PRIVATE = "private"
    private const val LATER_MINUTES = 10

    private fun store(context: Context) = context.getSharedPreferences("bells", Context.MODE_PRIVATE)

    /** While the app is locked by its member, a notification says that there is a reminder, and not which. */
    fun setPrivate(context: Context, on: Boolean) = store(context).edit().putBoolean(PRIVATE, on).apply()

    private fun wall() = SimpleDateFormat("yyyy-MM-dd'T'HH:mm", Locale.US)

    /** [bells] are all that must still ring; [open] are the ids of every reminder not yet done. */
    @Synchronized
    fun sync(context: Context, bells: List<Bell>, open: Set<Int>) {
        val old = read(context)
        // One put off from the notification keeps its new minute while its reminder is still open.
        val putOff = old.filter { it.later && it.id in open && bells.none { b -> b.id == it.id } }
        // One that is due but whose alarm Android is still holding back rings now instead of being lost.
        val now = System.currentTimeMillis()
        old.filter { it.id in open && millis(it) <= now && bells.none { b -> b.id == it.id } }.forEach { ring(context, it.id) }
        val list = bells + putOff.filter { millis(it) > now }
        old.filter { was -> list.none { it.id == was.id } }.forEach { cancelAlarm(context, it.id) }
        write(context, list)
        list.forEach { setAlarm(context, it) }
        val shown = context.getSystemService(NotificationManager::class.java)
        shown.activeNotifications.filter { it.notification.channelIdOrNull() == CHANNEL && it.id !in open }
            .forEach { shown.cancel(it.id) }
    }

    /** After a restart, an update, or a new time zone. What was missed while the phone was off rings now. */
    @Synchronized
    fun restore(context: Context) {
        val now = System.currentTimeMillis()
        read(context).forEach { if (millis(it) <= now) ring(context, it.id) else setAlarm(context, it) }
    }

    @Synchronized
    fun ring(context: Context, id: Int) {
        val list = read(context)
        val bell = list.firstOrNull { it.id == id } ?: return
        write(context, list - bell)
        val manager = context.getSystemService(NotificationManager::class.java)
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(CHANNEL, "Reminders", NotificationManager.IMPORTANCE_HIGH)
            channel.description = "Rings at the time you chose"
            manager.createNotificationChannel(channel)
            Notification.Builder(context, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context).setPriority(Notification.PRIORITY_HIGH).setDefaults(Notification.DEFAULT_ALL)
        }
        val open = PendingIntent.getActivity(
            context, id, Intent(context, MainActivity::class.java).setAction(ACTION_OPEN),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val hidden = store(context).getBoolean(PRIVATE, false)
        val title = if (hidden) "A reminder" else bell.words
        val line = if (hidden) "Open the app to read it" else "Reminder"
        builder.setSmallIcon(R.drawable.ic_bell)
            .setContentTitle(title)
            .setContentText(line)
            .setStyle(Notification.BigTextStyle().bigText(line).setBigContentTitle(title))
            .setCategory(Notification.CATEGORY_REMINDER)
            .setContentIntent(open)
            .setAutoCancel(true)
            .addAction(Notification.Action.Builder(null, "Done", answer(context, ACTION_DONE, bell)).build())
            .addAction(Notification.Action.Builder(null, "In 10 minutes", answer(context, ACTION_LATER, bell)).build())
        // With notifications switched off this shows nothing; the reminder still stands on Today.
        manager.notify(id, builder.build())
    }

    /** Done from the notification: remembered here until the app is next open and writes it down. */
    @Synchronized
    fun done(context: Context, id: Int, uid: String) {
        clear(context, id)
        val answers = JSONArray(store(context).getString(ANSWERS, "[]"))
        answers.put(JSONObject().put("uid", uid).put("at", System.currentTimeMillis()))
        store(context).edit().putString(ANSWERS, answers.toString()).commit()
    }

    @Synchronized
    fun later(context: Context, id: Int, uid: String, words: String) {
        clear(context, id)
        val at = wall().format(System.currentTimeMillis() + LATER_MINUTES * 60_000L)
        val bell = Bell(id, uid, words, at, later = true)
        write(context, read(context).filter { it.id != id } + bell)
        setAlarm(context, bell)
    }

    @Synchronized
    fun takeAnswers(context: Context): List<Map<String, Any>> {
        val answers = JSONArray(store(context).getString(ANSWERS, "[]"))
        store(context).edit().remove(ANSWERS).commit()
        return (0 until answers.length()).map { i ->
            answers.getJSONObject(i).let { mapOf("uid" to it.getString("uid"), "at" to it.getLong("at")) }
        }
    }

    fun canBeExact(context: Context) = Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
        context.getSystemService(AlarmManager::class.java).canScheduleExactAlarms()

    private fun clear(context: Context, id: Int) = context.getSystemService(NotificationManager::class.java).cancel(id)

    private fun setAlarm(context: Context, bell: Bell) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        val ring = ringIntent(context, bell.id)
        if (canBeExact(context)) {
            alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, millis(bell), ring)
        } else {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, millis(bell), ring)
        }
    }

    private fun cancelAlarm(context: Context, id: Int) =
        context.getSystemService(AlarmManager::class.java).cancel(ringIntent(context, id))

    private fun millis(bell: Bell) = wall().parse(bell.at)!!.time

    private fun ringIntent(context: Context, id: Int) = PendingIntent.getBroadcast(
        context, id, receiver(context, ACTION_RING, id),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun answer(context: Context, action: String, bell: Bell) = PendingIntent.getBroadcast(
        context, bell.id, receiver(context, action, bell.id).putExtra("uid", bell.uid).putExtra("words", bell.words),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun receiver(context: Context, action: String, id: Int) =
        Intent(context, BellReceiver::class.java).setAction(action).setData(Uri.parse("castle://bell/$id"))

    private fun Notification.channelIdOrNull() =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) channelId else CHANNEL

    private fun read(context: Context): List<Bell> {
        val list = JSONArray(store(context).getString(LIST, "[]"))
        return (0 until list.length()).map { i ->
            list.getJSONObject(i).let {
                Bell(it.getInt("id"), it.getString("uid"), it.getString("words"), it.getString("at"), it.getBoolean("later"))
            }
        }
    }

    private fun write(context: Context, bells: List<Bell>) {
        val list = JSONArray()
        bells.forEach {
            list.put(
                JSONObject().put("id", it.id).put("uid", it.uid).put("words", it.words).put("at", it.at)
                    .put("later", it.later),
            )
        }
        store(context).edit().putString(LIST, list.toString()).commit()
    }
}
