package dev.akshay.apex

import android.app.Activity
import android.os.Bundle
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Button

/** Local permission rationale linked from the OS Health Connect screen. */
class PermissionsRationaleActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val layout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            val padding = (24 * resources.displayMetrics.density).toInt()
            setPadding(padding, padding, padding, padding)
        }
        layout.addView(TextView(this).apply {
            textSize = 24f
            text = "APEX — Steps access"
        })
        layout.addView(TextView(this).apply {
            textSize = 16f
            text = "\nAPEX requests read-only access to Steps in Health Connect so it can display daily step totals, estimate distance using your own step length, and show your activity history. APEX imports daily totals for the latest seven days when you open or refresh the app. No raw step records, source names, heart rate, medical data or GPS locations are read. Daily totals are cached on the phone and synced to your APEX cloud account when connected.\n\nYou can switch off sync and clear imported totals in the Activity section, or revoke Steps access in Health Connect settings. Manual logging works without this permission. Uninstalling clears local data but leaves synced records in your account."
        })
        layout.addView(Button(this).apply {
            text = "Close"
            setOnClickListener { finish() }
        })
        setContentView(ScrollView(this).apply { addView(layout) })
    }
}
