package dev.akshay.apex
import android.app.PendingIntent
import android.appwidget.*
import android.content.*
import android.os.Bundle
import android.widget.RemoteViews
import android.view.View
import java.text.SimpleDateFormat
import java.util.*

class TodayWidget : AppWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray) {
        ids.forEach { draw(c,m,it) }
    }
    override fun onAppWidgetOptionsChanged(c: Context, m: AppWidgetManager, id: Int, options: Bundle) {
        draw(c,m,id)
    }
    companion object {
        fun refresh(c: Context, values: Map<*,*>) {
            val edit = c.getSharedPreferences("today",0).edit().clear()
            for ((k,v) in values) edit.putString(k.toString(),v.toString())
            edit.apply()
            val manager = AppWidgetManager.getInstance(c)
            manager.getAppWidgetIds(ComponentName(c,TodayWidget::class.java)).forEach { draw(c,manager,it) }
        }
        private fun draw(c: Context,m: AppWidgetManager,id: Int) {
            val prefs = c.getSharedPreferences("today",0)
            val today = SimpleDateFormat("yyyy-MM-dd",Locale.US).format(Date())
            val valid = today == prefs.getString("day","")
            val opts = m.getAppWidgetOptions(id)
            val small = opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH) < 175
            val short = opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT) < 85
            val views = RemoteViews(c.packageName,R.layout.apex_today)
            val light = prefs.getString("theme","") == "Light"
            views.setInt(R.id.today_panel,"setBackgroundColor",if(light) 0xfffffaf3.toInt() else 0xff101010.toInt())
            views.setTextColor(R.id.today_values,if(light) 0xff101010.toInt() else 0xfffffaf3.toInt())
            views.setTextViewText(R.id.today_title, if(valid) "APEX   " + prefs.getString("title","") else "APEX")
            views.setTextViewText(R.id.today_values, if(valid) prefs.getString(if(small) "compact" else "values","") else "Open APEX to refresh")
            views.setViewVisibility(R.id.today_actions,if(small) View.GONE else View.VISIBLE)
            views.setViewVisibility(R.id.today_title,if(short && !small) View.GONE else View.VISIBLE)
            fun link(view: Int, route: String) {
                val intent = Intent(c,MainActivity::class.java).setAction("apex.$route").addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
                views.setOnClickPendingIntent(view,PendingIntent.getActivity(c,view,intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
            }
            link(R.id.today_panel,"home")
            link(R.id.quick_train,"train")
            link(R.id.quick_water,"water")
            link(R.id.quick_food,"food")
            m.updateAppWidget(id,views)
        }
    }
}
