
package dev.taptrack.taptrack.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import dev.taptrack.taptrack.MainActivity
import dev.taptrack.taptrack.R
import org.json.JSONObject
import java.util.Calendar

class TapTrackWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = render(context)

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            REFRESH, Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED -> render(context)
            else -> super.onReceive(context, intent)
        }
    }

    override fun onDisabled(context: Context) {
        context.getSystemService(AlarmManager::class.java).cancel(refreshIntent(context))
    }

    companion object {
        private const val PREFS = "taptrack_schedule_widget"
        private const val SNAPSHOT = "snapshot"
        private const val REFRESH = "dev.taptrack.taptrack.widget.REFRESH"

        fun publish(context: Context, snapshot: String) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit().putString(SNAPSHOT, snapshot).apply()
            render(context)
        }

        private data class Slot(
            val item: JSONObject, val startAt: Long, val endAt: Long, val daysAway: Int,
        )

        private fun render(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, TapTrackWidgetProvider::class.java))
            if (ids.isEmpty()) return
            val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(SNAPSHOT, null)
            val snapshot = runCatching { raw?.let(::JSONObject) }.getOrNull()
            val now = System.currentTimeMillis()
            val items = snapshot?.optJSONArray("items")
            val slots = buildList {
                if (items == null) return@buildList
                for (index in 0 until items.length()) {
                    val item = items.optJSONObject(index) ?: continue
                    val day = item.optInt("day")
                    if (day !in 1..7) continue
                    val start = minutes(item.optString("start")) ?: continue
                    val end = minutes(item.optString("end")) ?: continue
                    if (start >= end) continue
                    for (offset in 0..7) {
                        val date = Calendar.getInstance().apply {
                            timeInMillis = now
                            add(Calendar.DAY_OF_YEAR, offset)
                        }
                        val isoDay = (date.get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1
                        if (isoDay != day) continue
                        val startAt = atMinutes(date, start)
                        val endAt = atMinutes(date, end)
                        if (endAt > now) add(Slot(item, startAt, endAt, offset))
                    }
                }
            }
            val current = slots.filter { it.startAt <= now }.minByOrNull { it.endAt }
            val upcoming = slots.filter { it.startAt > now }.minByOrNull { it.startAt }
            val selected = current ?: upcoming
            val signedIn = snapshot?.optBoolean("signedIn") == true
            val views = RemoteViews(context.packageName, R.layout.widget_taptrack_schedule)
            views.setOnClickPendingIntent(R.id.widget_root, open(context, null, 0))
            val (status, title, details) = when {
                selected != null -> Triple(
                    context.getString(if (current != null) R.string.widget_now else R.string.widget_next),
                    selected.item.optString("label"),
                    describe(context, selected),
                )
                signedIn -> Triple(
                    context.getString(R.string.widget_brand),
                    context.getString(R.string.widget_no_classes),
                    context.getString(R.string.widget_no_classes_hint),
                )
                else -> Triple(
                    context.getString(R.string.widget_brand),
                    context.getString(R.string.widget_open_app),
                    context.getString(R.string.widget_sign_in),
                )
            }
            views.setTextViewText(R.id.widget_status, status)
            views.setTextViewText(R.id.widget_title, title)
            views.setTextViewText(R.id.widget_details, details)
            views.setViewVisibility(R.id.widget_details, if (details.isEmpty()) View.GONE else View.VISIBLE)
            val courseId = selected?.item?.optString("courseId").orEmpty()
            // Scanning only makes sense for a professor's class on today's date.
            val canScan = snapshot?.optBoolean("professor") == true &&
                courseId.isNotBlank() && selected?.daysAway == 0
            views.setViewVisibility(R.id.widget_scan, if (canScan) View.VISIBLE else View.GONE)
            if (canScan) {
                val link = Uri.Builder().scheme("taptrack").authority("scan")
                    .appendQueryParameter("courseId", courseId).build()
                views.setOnClickPendingIntent(R.id.widget_scan, open(context, link, 1))
            }
            manager.updateAppWidget(ids, views)
            val next = listOfNotNull(current?.endAt, upcoming?.startAt).minOrNull()
            val alarm = context.getSystemService(AlarmManager::class.java)
            val pending = refreshIntent(context)
            if (next == null) alarm.cancel(pending)
            else alarm.setWindow(AlarmManager.RTC, next, 10 * 60 * 1000L, pending)
        }

        // `Tomorrow · CS-3101 · 1:30 PM – 3:00 PM · Lab 304`, in the phone's 12/24-hour style.
        private fun describe(context: Context, slot: Slot): String {
            val clock = android.text.format.DateFormat.getTimeFormat(context)
            val day = when (slot.daysAway) {
                0 -> ""
                1 -> context.getString(R.string.widget_tomorrow)
                in 2..6 -> android.text.format.DateFormat.format("EEEE", slot.startAt).toString()
                // A week out, a bare weekday would read as today's.
                else -> android.text.format.DateFormat.format("EEE, MMM d", slot.startAt).toString()
            }
            val time = clock.format(java.util.Date(slot.startAt)) + " – " +
                clock.format(java.util.Date(slot.endAt))
            val room = slot.item.optString("room").takeUnless { it.equals("TBA", true) }.orEmpty()
            return listOf(day, slot.item.optString("section"), time, room)
                .filter(String::isNotBlank).joinToString(" · ")
        }

        private fun refreshIntent(context: Context) = PendingIntent.getBroadcast(
            context, 0, Intent(context, TapTrackWidgetProvider::class.java).setAction(REFRESH),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        private fun open(context: Context, uri: Uri?, id: Int) = PendingIntent.getActivity(
            context, id, Intent(context, MainActivity::class.java)
                .setAction(if (uri == null) Intent.ACTION_MAIN else Intent.ACTION_VIEW)
                .setData(uri).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        private fun minutes(time: String): Int? {
            val parts = time.split(':')
            if (parts.size != 2) return null
            val hour = parts[0].toIntOrNull() ?: return null
            val minute = parts[1].toIntOrNull() ?: return null
            return if (hour in 0..23 && minute in 0..59) hour * 60 + minute else null
        }

        private fun atMinutes(date: Calendar, minutes: Int) = (date.clone() as Calendar).apply {
            set(Calendar.HOUR_OF_DAY, minutes / 60)
            set(Calendar.MINUTE, minutes % 60)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
    }
}
