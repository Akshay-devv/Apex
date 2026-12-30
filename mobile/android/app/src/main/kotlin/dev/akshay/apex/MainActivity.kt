package dev.akshay.apex

import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Process
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var permissionResult: MethodChannel.Result? = null
    private var shortcut: String? = null
    override fun onNewIntent(intent: Intent) {
        if (intent.action in setOf("apex.home","apex.food","apex.water","apex.train")) shortcut = intent.action
        super.onNewIntent(intent)
    }
    private var stepsBridge: StepsBridge? = null
    private var backupBridge: BackupBridge? = null

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        backupBridge?.onActivityResult(requestCode, resultCode, data)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 9012) {
            permissionResult?.success(grantResults.firstOrNull() == 0)
            permissionResult = null
        } else stepsBridge?.onPermissionResult(requestCode)
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        shortcut = intent.action?.takeIf { it in setOf("apex.home","apex.food","apex.water","apex.train") }
        val messenger = engine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "dev.akshay.apex/alerts").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "sync" -> result.success(ApexAlerts.sync(this, org.json.JSONObject(call.arguments as Map<*, *>)))
                    "widget" -> {
                        TodayWidget.refresh(this,call.arguments as Map<*,*>)
                        result.success(null)
                    }
                    "shortcut" -> { result.success(shortcut); shortcut = null }
                    "offer" -> {
                        val prefs = getSharedPreferences("apex_alerts",0)
                        val allowed = (getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager).areNotificationsEnabled()
                        if (prefs.getBoolean("offered",false) || prefs.getBoolean("asked",false)) result.success("skip")
                        else {
                            prefs.edit().putBoolean("offered",true).apply()
                            if (allowed) result.success("ask")
                            else if (Build.VERSION.SDK_INT >= 33 &&
                                checkSelfPermission("android.permission.POST_NOTIFICATIONS") != 0) {
                                permissionResult = result
                                ApexAlerts.request(this)
                            } else result.success("skip")
                        }
                    }
                    "permission" -> {
                        ApexAlerts.request(this)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) { result.error("alerts", "Notifications unavailable", null) }
        }
        stepsBridge = StepsBridge(this, messenger)
        backupBridge = BackupBridge(this, messenger)
        MethodChannel(messenger, "dev.akshay.apex/state", io.flutter.plugin.common.StandardMethodCodec.INSTANCE, messenger.makeBackgroundTaskQueue())
            .setMethodCallHandler { call, result ->
                try {
                    openOrCreateDatabase("apex.db", MODE_PRIVATE, null).use { db ->
                        db.execSQL("CREATE TABLE IF NOT EXISTS state(id INTEGER PRIMARY KEY, data TEXT NOT NULL)")
                        db.execSQL("CREATE TABLE IF NOT EXISTS cloud_cache(account TEXT PRIMARY KEY, data BLOB NOT NULL)")
                        when (call.method) {
                            "cacheRead" -> {
                                // Bounded chunks avoid Android CursorWindow limits on long histories.
                                val bytes = java.io.ByteArrayOutputStream()
                                val account = call.arguments as String
                                while (true) {
                                    val part = db.rawQuery(
                                        "SELECT substr(data, ?, 262144) FROM cloud_cache WHERE account=?",
                                        arrayOf((bytes.size() + 1).toString(), account)
                                    ).use { if (it.moveToFirst()) it.getBlob(0) else null } ?: break
                                    bytes.write(part)
                                    if (part.size < 262144) break
                                }
                                result.success(if (bytes.size() == 0) null else bytes.toString("UTF-8"))
                            }
                            "cacheWrite" -> {
                                val key = requireNotNull(call.argument<String>("account"))
                                val payload = requireNotNull(call.argument<String>("payload"))
                                db.beginTransaction()
                                try {
                                    db.execSQL("INSERT OR REPLACE INTO cloud_cache VALUES (?,?)",
                                        arrayOf(key, payload.toByteArray(Charsets.UTF_8)))
                                    if (call.argument<Boolean>("claim") == true) {
                                        db.execSQL("DELETE FROM state WHERE id=1")
                                    }
                                    db.setTransactionSuccessful()
                                } finally {
                                    db.endTransaction()
                                }
                                result.success(null)
                            }
                            "cacheClear" -> {
                                db.delete("cloud_cache", "account=?", arrayOf(call.arguments as String))
                                result.success(null)
                            }
                            "load" -> db.rawQuery("SELECT data FROM state WHERE id=1", null).use {
                                result.success(if (it.moveToFirst()) it.getString(0) else "{}")
                            }
                            "save" -> {
                                db.execSQL("INSERT OR REPLACE INTO state VALUES(1,?)", arrayOf(call.arguments as String))
                                result.success(null)
                            }
                            else -> result.notImplemented()
                        }
                    }
                } catch (e: Exception) {
                    result.error("storage", "Local storage unavailable", null)
                }
            }
        // Only screen-state transitions and reboot boundaries cross the channel.
        // Never inspect, retain, or return app names, notifications, or content.
        MethodChannel(messenger, "dev.akshay.apex/health", io.flutter.plugin.common.StandardMethodCodec.INSTANCE, messenger.makeBackgroundTaskQueue())
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "usageAccess" -> result.success(usageAccess())
                        "openUsageSettings" -> runOnUiThread {
                            try {
                                startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                                result.success(null)
                            } catch (e: Exception) {
                                result.error("settings", "Usage access settings unavailable", null)
                            }
                        }
                        "screenEvents" -> {
                            if (Build.VERSION.SDK_INT < 28 || usageAccess() != "granted") {
                                result.error("permission", "Usage access is not granted", null)
                            } else {
                                val start = call.argument<Number>("start")?.toLong()
                                val end = call.argument<Number>("end")?.toLong()
                                if (start == null || end == null || start < 0 || end <= start ||
                                    end > System.currentTimeMillis() || end - start > 49L * 60 * 60 * 1000) {
                                    result.error("range", "Invalid sleep window", null)
                                } else {
                                    val manager = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
                                    val events = manager.queryEvents(start, end)
                                    if (events == null) {
                                        result.error("unavailable", "Screen history unavailable", null)
                                    } else {
                                        val out = ArrayList<Map<String, Any>>()
                                        val event = UsageEvents.Event()
                                        while (events.hasNextEvent()) {
                                            events.getNextEvent(event)
                                            val type = when (event.eventType) {
                                                UsageEvents.Event.SCREEN_INTERACTIVE -> "on"
                                                UsageEvents.Event.SCREEN_NON_INTERACTIVE -> "off"
                                                UsageEvents.Event.DEVICE_SHUTDOWN, UsageEvents.Event.DEVICE_STARTUP -> "reset"
                                                else -> null
                                            }
                                            if (type != null) out.add(mapOf("at" to event.timeStamp, "type" to type))
                                        }
                                        result.success(out)
                                    }
                                }
                            }
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("health", "Phone activity is unavailable", null)
                }
            }
    }

    @Suppress("DEPRECATION")
    private fun usageAccess(): String {
        if (Build.VERSION.SDK_INT < 28) return "unsupported"
        val ops = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName)
        return if (mode == AppOpsManager.MODE_ALLOWED) "granted" else "denied"
    }
}
