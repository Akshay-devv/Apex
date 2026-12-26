package dev.akshay.apex

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        val messenger = engine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "dev.akshay.apex/state", io.flutter.plugin.common.StandardMethodCodec.INSTANCE, messenger.makeBackgroundTaskQueue())
            .setMethodCallHandler { call, result ->
                try {
                    openOrCreateDatabase("apex.db", MODE_PRIVATE, null).use { db ->
                        db.execSQL("CREATE TABLE IF NOT EXISTS state(id INTEGER PRIMARY KEY, data TEXT NOT NULL)")
                        when (call.method) {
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
    }
}
