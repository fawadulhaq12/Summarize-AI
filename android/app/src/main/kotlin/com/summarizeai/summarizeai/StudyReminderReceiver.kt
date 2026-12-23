package com.summarizeai.summarizeai

import android.app.AlarmManager
import android.app.KeyguardManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.net.Uri
import android.os.Build
import android.util.AtomicFile
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.FileNotFoundException
import java.net.HttpURLConnection
import java.net.URL
import java.util.UUID

class StudyReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED -> StudyAlarms.restore(context)
            StudyAlarms.DELIVER -> {
                val pending = goAsync()
                Thread { try { StudyAlarms.onAlarm(context.applicationContext) } finally { pending.finish() } }.start()
            }
            StudyAlarms.INTERACT -> {
                val parts = intent.data?.pathSegments ?: return
                if (parts.size != 4 || (Build.VERSION.SDK_INT >= 23 &&
                        context.getSystemService(KeyguardManager::class.java).isDeviceLocked)) return
                val at = parts[1].toLongOrNull() ?: return
                val version = parts[2].toIntOrNull() ?: return
                val pending = goAsync()
                Thread {
                    try {
                        val app = context.applicationContext
                        StudyAlarms.interact(app, parts[0], at, version, parts[3])?.let {
                            StudyProgressSync.submit(app, it, timeout = 2500)
                        }
                    } finally { pending.finish() }
                }.start()
            }
        }
    }
}

internal fun JSONArray.objects() = (0 until length()).map { getJSONObject(it) }

object StudyAlarms {
    const val CHANNEL = "study_reminders"
    const val TAP = "com.summarizeai.summarizeai.STUDY_TAP"
    const val DELIVER = "com.summarizeai.summarizeai.STUDY_DELIVER"
    const val INTERACT = "com.summarizeai.summarizeai.STUDY_INTERACT"
    const val QUIZ_SAVED = "quiz_saved"
    fun preferences(context: Context) = context.getSharedPreferences(CHANNEL, Context.MODE_PRIVATE)

    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= 26) {
            context.getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(CHANNEL, "Smart study reminders", NotificationManager.IMPORTANCE_HIGH)
            )
        }
    }

    fun allowed(context: Context): Boolean {
        val manager = context.getSystemService(NotificationManager::class.java)
        return (Build.VERSION.SDK_INT < 24 || manager.areNotificationsEnabled()) && (Build.VERSION.SDK_INT < 26 ||
            manager.getNotificationChannel(CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE)
    }

    private fun storage(context: Context) =
        AtomicFile(File(context.noBackupFilesDir, "study-notifications.json"))

    private fun read(context: Context): JSONObject = try {
        JSONObject(storage(context).readFully().toString(Charsets.UTF_8))
    } catch (_: FileNotFoundException) {
        JSONObject()
    }

    private fun write(context: Context, state: JSONObject) {
        val file = storage(context)
        val stream = file.startWrite()
        try {
            stream.write(state.toString().toByteArray(Charsets.UTF_8))
            file.finishWrite(stream)
        } catch (error: Exception) {
            file.failWrite(stream)
            throw error
        }
    }

    private fun sessions(state: JSONObject) = state.optJSONArray("sessions")?.objects().orEmpty()
    private fun previews(state: JSONObject) = state.optJSONArray("previews")?.objects().orEmpty()
    private fun outbox(state: JSONObject) = state.optJSONArray("outbox")?.objects().orEmpty()

    private fun alarm(context: Context, id: String, legacy: Boolean = false): PendingIntent {
        val intent = Intent(context, StudyReminderReceiver::class.java).apply {
            if (!legacy) action = DELIVER
            data = Uri.parse("summarizeai://study-alarm/$id")
        }
        return PendingIntent.getBroadcast(context, 0, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    private fun cancel(context: Context, id: String, legacy: Boolean = false) {
        context.getSystemService(AlarmManager::class.java).cancel(alarm(context, id, legacy))
        context.getSystemService(NotificationManager::class.java).cancel(id, 0)
    }

    private fun register(context: Context, state: JSONObject, force: Boolean = false) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        val now = System.currentTimeMillis()
        val next = sessions(state).filter { !it.has("state") && !it.optBoolean("suppressed") && deadline(it) > now }
            .minByOrNull { maxOf(it.getLong("at"), it.optLong("nextAttempt")) }
        val at = next?.let { maxOf(it.getLong("at"), it.optLong("nextAttempt")) } ?: 0L
        val operation = alarm(context, "next")
        if (!allowed(context) || next == null) {
            alarms.cancel(operation)
            StudyDeliveryJob.cancel(context)
            state.remove("nextAlarmAt")
            write(context, state)
            return
        }
        if (force || state.optLong("nextAlarmAt") != at) {
            val wake = if (at > now) at else now + 1000
            if (Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms()) {
                try { alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, wake, operation) }
                catch (_: SecurityException) { alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, wake, operation) }
            } else alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, wake, operation)
            state.put("nextAlarmAt", at)
            write(context, state)
        }
        StudyDeliveryJob.schedule(context, at, deadline(next))
    }

    private fun deadline(session: JSONObject) = minOf(session.optLong("deliveryDeadline", session.getLong("expiresAt")),
        session.getLong("expiresAt"), session.getLong("at") + 60 * 60 * 1000L)

    private fun migrateAlarms(context: Context, state: JSONObject) {
        if (state.optInt("alarmVersion") == 2) return
        val alarms = context.getSystemService(AlarmManager::class.java)
        sessions(state).forEach { alarms.cancel(alarm(context, it.getString("id"))) }
        state.put("alarmVersion", 2)
        write(context, state)
    }

    private fun clearLegacy(context: Context) {
        val prefs = preferences(context)
        val legacy = prefs.getString("scheduled", null) ?: return
        JSONArray(legacy).objects().forEach { cancel(context, it.getString("id"), legacy = true) }
        prefs.edit().remove("scheduled").apply()
    }

    @Synchronized
    fun setOwner(context: Context, owner: String?) {
        clearLegacy(context)
        val state = read(context)
        if (state.optString("owner").ifEmpty { null } == owner) {
            if (outbox(state).isNotEmpty()) StudyProgressSync.schedule(context)
            return
        }
        write(context, JSONObject().put("owner", owner))
        (sessions(state) + previews(state)).forEach { cancel(context, it.getString("id")) }
        context.getSystemService(AlarmManager::class.java).cancel(alarm(context, "next"))
        StudyDeliveryJob.cancel(context)
        StudyProgressSync.cancel(context)
        // Keep a normal notification tap on login only for the existing owner.
        preferences(context).edit().remove("pending").apply()
    }

    @Synchronized
    fun restore(context: Context) {
        clearLegacy(context)
        val state = read(context)
        migrateAlarms(context, state)
        val now = System.currentTimeMillis()
        val current = sessions(state).filter { it.getLong("expiresAt") > now }
        write(context, state.put("sessions", JSONArray(current)))
        ensureChannel(context)
        if (allowed(context)) register(context, read(context), true)
        if (outbox(state).isNotEmpty()) StudyProgressSync.schedule(context)
    }

    @Synchronized
    fun replace(context: Context, baseUrl: String, next: List<Map<String, Any>>) {
        ensureChannel(context)
        val state = read(context)
        migrateAlarms(context, state)
        val owner = state.optString("owner")
        val previous = sessions(state)
        val byId = previous.associateBy { it.getString("id") }
        val now = System.currentTimeMillis()
        val prepared = next.mapNotNull { record ->
            val session = JSONObject(record)
            val material = session.getJSONObject("material")
            // A stale Flutter response for a different account must leave the current store alone.
            check(owner.isNotEmpty() && owner == material.getString("owner")) { "Study account changed." }
            val old = byId[session.getString("id")]?.takeIf { it.getLong("at") == session.getLong("at") }
            if (session.getLong("expiresAt") <= now || (session.getLong("at") <= now && old == null)) {
                null
            } else {
                if (old != null) {
                    session.put("state", old.optJSONObject("state"))
                    if (old.has("nextAttempt")) session.put("nextAttempt", old.getLong("nextAttempt"))
                    if (old.has("suppressed")) session.put("suppressed", old.getBoolean("suppressed"))
                }
                session.put("endpoint", StudyProgressSync.endpoint(context, baseUrl, session))
            }
        }
        check(prepared.isEmpty() || allowed(context)) { "Android notification permission or channel is disabled." }
        if (prepared.isEmpty()) {
            previews(state).forEach { cancel(context, it.getString("id")) }
            state.remove("previews")
            state.remove("previewOwner")
            state.remove("previewPlanSet")
        }
        val newById = prepared.associateBy { it.getString("id") }
        val confirmed = previous.filter {
            it.getString("id") !in newById && it.getLong("expiresAt") > now &&
                it.optJSONObject("state")?.optString("syncStatus") == "confirmed"
        }
        val confirmedIds = confirmed.map { it.getString("id") }.toSet()
        write(context, state.put("sessions", JSONArray(prepared + confirmed)))
        try {
            previous.forEach { old ->
                val id = old.getString("id")
                val replacement = newById[id]
                if (replacement?.optLong("at") != old.getLong("at") && id !in confirmedIds) {
                    cancel(context, id)
                }
            }
            register(context, read(context), true)
        } catch (error: Exception) {
            prepared.forEach { cancel(context, it.getString("id")) }
            write(context, state.put("sessions", JSONArray(previous)))
            register(context, state, true)
            throw error
        }
        if (outbox(state).isNotEmpty()) StudyProgressSync.schedule(context)
    }

    @Synchronized
    fun onAlarm(context: Context) {
        deliveryLog(context, "Alarm receiver invoked")
        dispatchDue(context, true)
    }

    @Synchronized
    fun dispatchDue(context: Context, force: Boolean = false) {
        val now = System.currentTimeMillis()
        val state = read(context)
        sessions(state).filter { !it.has("state") && !it.optBoolean("suppressed") &&
            maxOf(it.getLong("at"), it.optLong("nextAttempt")) <= now && deadline(it) > now }
            .forEach { deliver(context, it.getString("id")) }
        register(context, read(context), force)
    }

    private fun deliver(context: Context, id: String) {
        val store = read(context)
        val session = sessions(store).firstOrNull { it.getString("id") == id }
        if (session == null) {
            deliveryLog(context, "Alarm no longer has an assigned study session")
            return
        }
        val now = System.currentTimeMillis()
        val late = now - session.getLong("at")
        val deadline = session.optLong("deliveryDeadline", session.getLong("expiresAt"))
        val skip = when {
            late !in 0..60 * 60 * 1000L || now >= minOf(deadline, session.getLong("expiresAt")) ->
                "Alarm is outside the valid study delivery window"
            session.has("state") -> "Alarm was already delivered"
            !allowed(context) -> "Android study notifications are disabled"
            else -> null
        }
        if (skip != null) {
            deliveryLog(context, skip)
            return
        }
        // A disconnected device cannot establish current account-wide limits or
        // pause state. Leave the material in history instead of posting stale content.
        val authorized = deliveryRequest(session, "delivery")
        if (authorized != true) {
            if (authorized == false && session.getLong("at") <= now) session.put("suppressed", true)
            else session.put("nextAttempt", now + 15_000)
            write(context, store)
            deliveryLog(context, "Study delivery unavailable or suppressed by server policy")
            return
        }
        session.put("state", StudyNotification.initialState(session))
        try {
            StudyNotification.post(context, session)
            write(context, store)
            deliveryRequest(session, "delivery-result?presented=true")
        } catch (error: Exception) {
            deliveryRequest(session, "delivery-result?presented=false")
            throw error
        }
        deliveryLog(context, "Posted study notification ${late}ms after its scheduled time")
    }

    private fun deliveryRequest(session: JSONObject, action: String): Boolean? {
        val endpoint = session.optString("endpoint").removeSuffix("notification-progress")
        if (endpoint.isEmpty()) return false
        val separator = if (action.contains('?')) '&' else '?'
        val connection = try { URL(endpoint + action + separator + "platform=android").openConnection() as HttpURLConnection }
        catch (_: Exception) { return null }
        return try {
            connection.requestMethod = "POST"
            connection.instanceFollowRedirects = false
            connection.connectTimeout = 2000
            connection.readTimeout = 2000
            connection.setRequestProperty("X-Study-Progress-Grant", session.getJSONObject("material").getString("deliveryGrant"))
            when (connection.responseCode) {
                in 200..299 -> if (action != "delivery") true else {
                    val result = JSONObject(connection.inputStream.bufferedReader().use { it.readText() })
                    if (result.optBoolean("allowed")) {
                        session.put("material", result.getJSONObject("material"))
                        true
                    } else {
                        result.optJSONObject("replacement")?.let { replacement ->
                            session.put("at", replacement.getLong("at"))
                            session.put("expiresAt", replacement.getLong("expires_at"))
                            session.put("deliveryDeadline", replacement.getLong("delivery_deadline"))
                            session.put("material", replacement.getJSONObject("material"))
                        }
                        false
                    }
                }
                401, 403, 404, 410 -> false
                else -> null
            }
        } catch (_: Exception) { null } finally { connection.disconnect() }
    }

    private fun deliveryLog(context: Context, message: String) {
        if ((context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0) {
            Log.d("StudyAlarmDelivery", message)
        }
    }

    @Synchronized
    fun showFixturePreviews(context: Context) {
        check((context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0)
        val store = read(context)
        val owner = store.optString("owner")
        if (owner.isEmpty() || !allowed(context)) return
        val now = System.currentTimeMillis()
        val fixtures = sessions(store).filter {
            it.getString("title").startsWith("Fixture — ") && it.getLong("at") > now &&
                it.getJSONObject("material").getString("owner") == owner
        }.distinctBy { it.getString("mode") }
        if (fixtures.size != 4) return
        val planSet = fixtures.map { it.getString("planId") }.sorted().joinToString(",")
        if (store.optString("previewPlanSet") == planSet) return
        previews(store).forEach { cancel(context, it.getString("id")) }
        val previews = fixtures.map { session ->
            JSONObject(session.toString()).apply {
                val realId = getString("id")
                put("id", UUID.nameUUIDFromBytes("study-fixture-preview/$realId".toByteArray()).toString())
                put("originalId", realId)
                put("preview", true)
                put("title", "Test · ${getString("title")}")
                put("at", now)
                put("expiresAt", now + 10 * 60 * 1000L)
                getJSONObject("material").remove("progress")
                put("state", StudyNotification.initialState(this))
            }
        }
        write(context, store.put("previews", JSONArray(previews)).put("previewPlanSet", planSet))
        previews.forEach { StudyNotification.post(context, it) }
    }

    @Synchronized
    fun interact(context: Context, id: String, at: Long, version: Int, action: String): JSONObject? {
        val store = read(context)
        val session = (sessions(store) + previews(store)).firstOrNull { it.getString("id") == id } ?: return null
        val state = session.optJSONObject("state") ?: return null
        val now = System.currentTimeMillis()
        if (at != session.getLong("at") || now !in at until session.getLong("expiresAt") || !allowed(context) ||
            state.getInt("version") != version || state.optBoolean("complete")) return null
        val change = StudyNotification.apply(session, action) ?: return null
        state.put("version", version + 1)
        val synchronize = change.recordProgress && !session.optBoolean("preview")
        var immediate: JSONObject? = null
        if (synchronize) {
            state.put("syncStatus", "pending")
            val existing = outbox(store).filterNot { it.getString("session") == id }
            val entry = JSONObject()
                .put("session", id)
                .put("version", UUID.randomUUID().toString())
                .put("endpoint", session.getString("endpoint"))
                .put("grant", session.getJSONObject("material").getString("grant"))
                .put("payload", StudyNotification.progress(session))
            store.put("outbox", JSONArray(existing + entry))
            if (StudyNotification.directQuiz(session)) {
                entry.put("includeResult", true)
                immediate = entry
            }
        }
        write(context, store)
        if (synchronize) StudyProgressSync.schedule(context)
        updateNotification(context, session)
        return immediate
    }

    private fun updateNotification(context: Context, session: JSONObject) {
        val state = session.getJSONObject("state")
        if (state.optBoolean("complete") && state.optString("syncStatus").isEmpty()) {
            context.getSystemService(NotificationManager::class.java).cancel(session.getString("id"), 0)
        } else StudyNotification.post(context, session)
    }

    @Synchronized
    fun queued(context: Context): List<JSONObject> = outbox(read(context))

    @Synchronized
    fun acknowledge(context: Context, version: String, submitted: Boolean, answers: JSONObject? = null) {
        val state = read(context)
        val entries = outbox(state)
        val entry = entries.firstOrNull { it.getString("version") == version } ?: return
        val id = entry.getString("session")
        val session = sessions(state).firstOrNull { it.getString("id") == id }
        val progress = session?.optJSONObject("state")
        if (progress != null && entry.optBoolean("includeResult")) {
            progress.put("answers", answers ?: JSONObject())
            progress.put("syncStatus", if (submitted) "confirmed" else "rejected")
        } else if (submitted) progress?.remove("syncStatus") else progress?.put("syncStatus", "rejected")
        write(context, state.put("outbox", JSONArray(entries.filterNot { it === entry })))
        val manager = context.getSystemService(NotificationManager::class.java)
        if (session != null && progress != null && System.currentTimeMillis() < session.getLong("expiresAt") &&
            allowed(context) && manager.activeNotifications.any { it.tag == id && it.id == 0 }) {
            updateNotification(context, session)
        }
        if (submitted && entry.optBoolean("includeResult")) {
            preferences(context).edit().putString(QUIZ_SAVED, version).apply()
        }
    }
}
