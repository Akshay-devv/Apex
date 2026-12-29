package dev.akshay.apex

import android.app.*
import android.content.*
import android.os.*
import android.provider.Settings
import org.json.JSONObject
import java.util.Calendar

class ApexAlerts : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val state = JSONObject(store(context).getString("state", "{}") ?: "{}")
        if (intent.action == "dev.akshay.apex.ALERT") {
            val key = intent.getStringExtra("key") ?: return
            if (intent.getLongExtra("at", -1) != store(context).getLong(key, 0)) return
            fire(context, state, key)
        } else sync(context, state)
    }

    companion object {
        private val types = listOf("rest", "train", "bed", "water", "recap")
        private val handler = Handler(Looper.getMainLooper())
        private var timer: Runnable? = null
        private fun store(c: Context) = c.getSharedPreferences("apex_alerts", Context.MODE_PRIVATE)
        private fun manager(c: Context) = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        private fun alarms(c: Context) = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        private fun id(key: String) = 101 + types.indexOf(key)
        fun request(a: Activity) {
            if (Build.VERSION.SDK_INT >= 33 && !store(a).getBoolean("asked", false)) {
                store(a).edit().putBoolean("asked", true).apply()
                a.requestPermissions(arrayOf("android.permission.POST_NOTIFICATIONS"), 9012)
            } else {
                a.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    android.net.Uri.parse("package:${a.packageName}")))
            }
        }

        private fun pending(c: Context, key: String, at: Long) = PendingIntent.getBroadcast(
            c, id(key), Intent(c, ApexAlerts::class.java).setAction("dev.akshay.apex.ALERT")
                .putExtra("key", key).putExtra("at", at),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

        private fun next(s: JSONObject, key: String): Long {
            if (!s.has(key)) return 0
            val now = System.currentTimeMillis()
            if (key == "rest") return s.optLong("until").takeIf { it > now } ?: 0
            val minutes = s.optInt(key)
            val day = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, minutes / 60)
                set(Calendar.MINUTE, minutes % 60)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            val limit = Calendar.getInstance().apply {
                timeInMillis = s.optLong("monday")
                add(Calendar.DATE, 7)
            }
            repeat(15) {
                val slot = (day.get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1
                fun includes(name: String): Boolean {
                    val arr = s.optJSONArray(name) ?: return false
                    return (0 until arr.length()).any { arr.optInt(it) == slot }
                }
                val eligible = when (key) {
                    "recap" -> slot == 1
                    "train" -> includes("days") && !(day.before(limit) && includes("done"))
                    else -> true
                }
                if (eligible && day.timeInMillis > now) return day.timeInMillis
                day.add(Calendar.DATE, 1)
            }
            return 0
        }

        private fun schedule(c: Context, s: JSONObject, key: String) {
            val at = next(s, key)
            val token = pending(c, key, at)
            alarms(c).cancel(token)
            store(c).edit().putLong(key, at).apply()
            if (at == 0L) return
            if (key == "rest") {
                alarms(c).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, token)
                // Foreground precision without requesting exact-alarm access.
                val app = c.applicationContext
                timer = Runnable {
                    if (store(app).getLong(key, 0) == at) fire(app, s, key)
                }.also { handler.postDelayed(it, (at - System.currentTimeMillis()).coerceAtLeast(1L)) }
            } else alarms(c).set(AlarmManager.RTC_WAKEUP, at, token)
        }

        private fun fire(c: Context, s: JSONObject, key: String) {
            if (!s.has(key) || !manager(c).areNotificationsEnabled()) return
            val due = store(c).getLong(key, 0)
            store(c).edit().putLong(key, 0).apply()
            val text = when (key) {
                "rest" -> "Rest complete. Ready for your next set?"
                "train" -> "Your scheduled workout is ready."
                "water" -> "Time for a water break."
                "bed" -> "Time to wind down."
                "recap" -> {
                    val start = Calendar.getInstance().apply { timeInMillis = s.optLong("monday") }
                    val end = start.clone() as Calendar
                    end.add(Calendar.DATE, 7)
                    val count = when {
                        due in start.timeInMillis until (start.timeInMillis + 86400000L) -> s.optInt("previous")
                        due in end.timeInMillis until (end.timeInMillis + 86400000L) -> s.optJSONArray("done")?.length() ?: 0
                        else -> 0
                    }
                    "Last week: $count planned workouts logged. See Progress."
                }
                else -> return
            }
            if (System.currentTimeMillis() - due < (if (key == "rest") 60000L else 3600000L))
                post(c, key, text, 0)
            if (key != "rest") schedule(c, s, key)
        }

        @Suppress("DEPRECATION")
        private fun post(c: Context, key: String, text: String, start: Long) {
            val live = key == "live"
            val channel = if (live) "workout" else "reminders"
            val builder = if (Build.VERSION.SDK_INT >= 26) {
                manager(c).createNotificationChannel(NotificationChannel(channel,
                    if (live) "Workout in progress" else "Reminders",
                    if (live) NotificationManager.IMPORTANCE_LOW else NotificationManager.IMPORTANCE_DEFAULT))
                Notification.Builder(c, channel)
            } else Notification.Builder(c)
            val open = PendingIntent.getActivity(c, 0, Intent(c, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP), PendingIntent.FLAG_IMMUTABLE)
            builder.setSmallIcon(R.drawable.ic_apex_alert).setContentTitle(if (live) "APEX · Training" else "APEX")
                .setContentText(text).setStyle(Notification.BigTextStyle().bigText(text))
                .setVisibility(Notification.VISIBILITY_PRIVATE).setContentIntent(open)
                .setOngoing(live).setOnlyAlertOnce(live).setAutoCancel(!live)
            if (live && start > 0) builder.setWhen(start).setUsesChronometer(true)
            if (!live && Build.VERSION.SDK_INT < 26) builder.setDefaults(Notification.DEFAULT_ALL)
            manager(c).notify(id(key), builder.build())
        }

        fun sync(c: Context, s: JSONObject): Boolean {
            val enabled = manager(c).areNotificationsEnabled()
            timer?.let { handler.removeCallbacks(it) }
            timer = null
            val state = if (enabled) s else JSONObject()
            if (!state.has("live")) state.remove("session")
            store(c).edit().putString("state", state.toString()).apply()
            for (key in types) {
                if (!state.has(key) || key == "rest") manager(c).cancel(id(key))
                if (state.has(key) || store(c).getLong(key, 0) != 0L) schedule(c, state, key)
            }
            if (state.has("live") && !state.isNull("session"))
                post(c, "live", state.optString("session"), state.optLong("start"))
            else manager(c).cancel(id("live"))
            return enabled
        }
    }
}
