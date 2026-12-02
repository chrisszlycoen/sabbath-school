package rw.rcasda.app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

object SabbathReminders {
    private const val CHANNEL = "sabbath"
    private fun prefs(context: Context) = context.getSharedPreferences("sabbath-reminders", Context.MODE_PRIVATE)
    private fun pending(context: Context, id: Int, end: Long = 0, title: String = "", body: String = ""): PendingIntent = PendingIntent.getBroadcast(
        context, id, Intent(context, SabbathReminderReceiver::class.java).putExtra("end", end).putExtra("title", title).putExtra("body", body),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    fun cancel(context: Context) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        for (id in 0..7) alarms.cancel(pending(context, id))
        prefs(context).edit().clear().apply()
    }
    fun schedule(context: Context, times: List<Map<String, Number>>, title: String, body: String) {
        cancel(context)
        val rows = JSONArray()
        times.take(8).forEach { row -> rows.put(JSONObject().put("start", row["start"]?.toLong()).put("end", row["end"]?.toLong())) }
        prefs(context).edit().putString("times", rows.toString()).putString("title", title).putString("body", body).apply()
        restore(context)
    }
    fun restore(context: Context) {
        val prefs = prefs(context)
        val rows = try { JSONArray(prefs.getString("times", "[]")) } catch (_: Exception) { return }
        val alarms = context.getSystemService(AlarmManager::class.java)
        val now = System.currentTimeMillis()
        for (id in 0 until rows.length()) {
            val row = rows.getJSONObject(id)
            val start = row.optLong("start")
            // Do not send a late reminder after Sabbath, or notify again on reboot.
            if (start <= now) continue
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, start,
                pending(context, id, row.optLong("end"), prefs.getString("title", "Happy Sabbath")!!, prefs.getString("body", "SabbathLight")!!))
        }
    }
    fun notify(context: Context, intent: Intent) {
        if (System.currentTimeMillis() >= intent.getLongExtra("end", 0)) return
        val manager = context.getSystemService(NotificationManager::class.java)
        if (!manager.areNotificationsEnabled()) return
        if (Build.VERSION.SDK_INT >= 26) manager.createNotificationChannel(NotificationChannel(CHANNEL, "Sabbath reminders", NotificationManager.IMPORTANCE_DEFAULT))
        val open = PendingIntent.getActivity(context, 0, Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL) else Notification.Builder(context)
        val notification = builder.setSmallIcon(R.drawable.ic_sabbath_notification).setContentTitle(intent.getStringExtra("title"))
            .setContentText(intent.getStringExtra("body")).setContentIntent(open).setAutoCancel(true).build()
        try { manager.notify(781, notification) } catch (_: SecurityException) { /* Notification permission was revoked. */ }
    }
}
class SabbathReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) { SabbathReminders.notify(context, intent) }
}
class SabbathBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) { if (intent.action == Intent.ACTION_BOOT_COMPLETED) SabbathReminders.restore(context) }
}
