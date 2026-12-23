package com.summarizeai.summarizeai

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import org.json.JSONObject
import android.text.format.DateFormat
import java.util.Date

class TaskReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED -> TaskAlarms.restore(context)
            TaskAlarms.ALARM -> TaskAlarms.deliver(context, intent)
        }
    }
}

internal object TaskAlarms {
    const val ALARM = "com.summarizeai.summarizeai.TASK_REMINDER"
    const val TAP = "com.summarizeai.summarizeai.OPEN_TASK_REMINDER"
    const val COMPLETE_TAP = "com.summarizeai.summarizeai.COMPLETE_TASK_REMINDER"
    private const val CHANNEL = "task_reminders"
    private const val NOTIFICATION_ID = 1

    private fun prefs(context: Context) = context.getSharedPreferences("task_reminders", Context.MODE_PRIVATE)
    private fun alarms(context: Context) = context.getSystemService(AlarmManager::class.java)
    private fun notifications(context: Context) = context.getSystemService(NotificationManager::class.java)

    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= 26) {
            notifications(context).createNotificationChannel(
                NotificationChannel(CHANNEL, "Task reminders", NotificationManager.IMPORTANCE_DEFAULT)
            )
        }
    }

    fun allowed(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= 33 &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return false
        return notifications(context).areNotificationsEnabled() &&
            (Build.VERSION.SDK_INT < 26 ||
                notifications(context).getNotificationChannel(CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE)
    }

    private fun scheduled(context: Context) = JSONObject(prefs(context).getString("tasks", "{}") ?: "{}")
    private fun history(context: Context, owner: String) = JSONObject(prefs(context).getString("history.$owner", "{}") ?: "{}")
    private fun historyKey(id: String, at: Long) = "task:$id:$at"

    fun inboxHistory(context: Context, owner: String?): List<Map<String, Any>> {
        if (owner == null || prefs(context).getString("owner", null) != owner) return emptyList()
        val records = history(context, owner)
        return records.keys().asSequence().mapNotNull { key ->
            val record = records.optJSONObject(key) ?: return@mapNotNull null
            mapOf("id" to key, "task_id" to record.getString("task_id"),
                "received_ms" to record.getLong("received_ms"), "read" to record.optBoolean("read"))
        }.toList()
    }
    private fun tag(id: String) = "task:$id"

    private fun alarmIntent(context: Context, id: String) =
        Intent(context, TaskReminderReceiver::class.java).apply {
            action = ALARM
            data = Uri.Builder().scheme("summarizeai").authority("task").appendPath(id).build()
        }

    private fun cancel(context: Context, id: String) {
        PendingIntent.getBroadcast(context, 0, alarmIntent(context, id),
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE)?.let {
            alarms(context).cancel(it)
            it.cancel()
        }
        notifications(context).cancel(tag(id), NOTIFICATION_ID)
    }

    private fun register(context: Context, owner: String, id: String, record: JSONObject) {
        val at = record.getLong("at")
        if (at <= System.currentTimeMillis()) return
        val intent = alarmIntent(context, id).putExtra("owner", owner).putExtra("at", at)
        val pending = PendingIntent.getBroadcast(context, 0, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        alarms(context).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pending)
    }

    fun sync(context: Context, owner: String?, tasks: List<Map<String, Any>>?) {
        val preferences = prefs(context)
        val previous = scheduled(context)
        val changedOwner = owner != preferences.getString("owner", null)
        if (!changedOwner && tasks == null) return

        val next = JSONObject()
        if (owner != null && tasks != null) {
            for (task in tasks) {
                val id = task["id"] as String
                next.put(id, JSONObject().put("title", task["title"] as String).put("at", (task["at"] as Number).toLong()))
            }
        }
        for (id in previous.keys()) {
            if (changedOwner || previous.optJSONObject(id)?.toString() != next.optJSONObject(id)?.toString()) {
                cancel(context, id)
            }
        }
        val edit = preferences.edit().putString("owner", owner).putString("tasks", next.toString())
        if (changedOwner) edit.remove("pending_owner").remove("pending_task").remove("pending_complete")
        check(edit.commit())
        if (owner != null) {
            for (id in next.keys()) {
                // Reusing the same PendingIntent replaces its alarm without creating duplicates.
                register(context, owner, id, next.getJSONObject(id))
            }
        }
    }

    fun restore(context: Context) {
        val owner = prefs(context).getString("owner", null) ?: return
        val tasks = scheduled(context)
        for (id in tasks.keys()) register(context, owner, id, tasks.getJSONObject(id))
    }

    fun deliver(context: Context, intent: Intent) {
        val owner = prefs(context).getString("owner", null) ?: return
        if (intent.getStringExtra("owner") != owner) return
        val id = intent.data?.lastPathSegment ?: return
        val task = scheduled(context).optJSONObject(id) ?: return
        val at = task.getLong("at")
        val now = System.currentTimeMillis()
        if (intent.getLongExtra("at", -1) != at || now < at) return
        ensureChannel(context)
        if (!allowed(context)) return
        val open = Intent(context, MainActivity::class.java).apply {
            action = TAP
            data = Uri.Builder().scheme("summarizeai").authority("open-task").appendPath(id).build()
            flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra("owner", owner)
            putExtra("at", at)
        }
        val pending = PendingIntent.getActivity(context, 0, open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val complete = PendingIntent.getActivity(context, 0, Intent(open).apply {
            action = COMPLETE_TAP
            data = Uri.Builder().scheme("summarizeai").authority("complete-task").appendPath(id).build()
        }, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val title = task.getString("title")
        val time = DateFormat.getTimeFormat(context).format(Date(at))
        val publicVersion = builder(context).setSmallIcon(android.R.drawable.ic_popup_reminder)
            .setContentTitle("Task reminder").build()
        val notification = builder(context)
            .setSmallIcon(android.R.drawable.ic_popup_reminder)
            .setContentTitle(title)
            .setContentText("Task reminder · $time")
            .setStyle(Notification.BigTextStyle().bigText("$title\nScheduled reminder: $time"))
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setPublicVersion(publicVersion)
            .setContentIntent(pending)
            .addAction(android.R.drawable.ic_menu_save, "Mark Complete", complete)
            .setAutoCancel(true)
            .build()
        notifications(context).notify(tag(id), NOTIFICATION_ID, notification)
        val records = history(context, owner)
        val key = historyKey(id, at)
        if (!records.has(key)) {
            records.put(key, JSONObject().put("task_id", id).put("received_ms", now).put("read", false))
            prefs(context).edit().putString("history.$owner", records.toString()).apply()
        }
    }

    @Suppress("DEPRECATION")
    private fun builder(context: Context): Notification.Builder =
        if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL) else Notification.Builder(context)

    fun rememberTap(context: Context, owner: String, task: String, complete: Boolean, at: Long) {
        val preferences = prefs(context)
        if (preferences.getString("owner", null) == owner) {
            val records = history(context, owner)
            records.optJSONObject(historyKey(task, at))?.put("read", true)
            preferences.edit().putString("pending_owner", owner).putString("pending_task", task).putBoolean("pending_complete", complete)
                .putString("history.$owner", records.toString()).apply()
        }
    }

    fun consumeTap(context: Context, owner: String?): Map<String, Any>? {
        val preferences = prefs(context)
        if (owner == null || preferences.getString("pending_owner", null) != owner) return null
        val task = preferences.getString("pending_task", null) ?: return null
        val complete = preferences.getBoolean("pending_complete", false)
        if (!preferences.edit().remove("pending_owner").remove("pending_task").remove("pending_complete").commit()) return null
        return mapOf("taskId" to task, "complete" to complete)
    }
}
