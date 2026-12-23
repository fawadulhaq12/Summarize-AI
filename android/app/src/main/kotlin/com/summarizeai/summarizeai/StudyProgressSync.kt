package com.summarizeai.summarizeai

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.content.pm.ApplicationInfo
import android.os.Handler
import android.os.Looper
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URI
import java.net.URL
import java.util.UUID

class StudyProgressSync : JobService() {
    private var worker: Thread? = null

    override fun onStartJob(params: JobParameters): Boolean {
        worker = Thread {
            for (entry in StudyAlarms.queued(this)) {
                if (Thread.currentThread().isInterrupted) break
                submit(this, entry)
            }
            val completedWorker = Thread.currentThread()
            Handler(Looper.getMainLooper()).post {
                if (worker === completedWorker) {
                    worker = null
                    jobFinished(params, StudyAlarms.queued(this).isNotEmpty())
                }
            }
        }.apply { start() }
        return true
    }

    override fun onStopJob(params: JobParameters): Boolean {
        worker?.interrupt()
        worker = null
        return true
    }

    companion object {
        private const val JOB_ID = 87341
        private val submitting = mutableSetOf<String>()

        fun submit(context: Context, entry: JSONObject, timeout: Int = 8_000) {
            val version = entry.getString("version")
            if (!synchronized(submitting) { submitting.add(version) }) return
            try {
                if (StudyAlarms.queued(context).none { it.getString("version") == version }) return
                upload(entry, timeout)?.let { (saved, answers) ->
                    if (!Thread.currentThread().isInterrupted) StudyAlarms.acknowledge(context, version, saved, answers)
                }
            } finally {
                synchronized(submitting) { submitting.remove(version) }
            }
        }

        private fun upload(entry: JSONObject, timeout: Int): Pair<Boolean, JSONObject?>? {
            val includeResult = entry.optBoolean("includeResult")
            val url = entry.getString("endpoint") + if (includeResult) "?include_result=true" else ""
            val connection = URL(url).openConnection() as HttpURLConnection
            return try {
                val data = entry.getJSONObject("payload").toString().toByteArray(Charsets.UTF_8)
                connection.requestMethod = "PUT"
                connection.instanceFollowRedirects = false
                connection.connectTimeout = timeout
                connection.readTimeout = timeout
                connection.doOutput = true
                connection.setRequestProperty("Content-Type", "application/json")
                connection.setRequestProperty("X-Study-Progress-Grant", entry.getString("grant"))
                connection.setFixedLengthStreamingMode(data.size)
                connection.outputStream.use { it.write(data) }
                when (connection.responseCode) {
                    200 -> {
                        val answers = JSONObject(connection.inputStream.bufferedReader().use { it.readText() }).getJSONObject("answers")
                        val question = entry.getJSONObject("payload").getJSONObject("answers").keys().asSequence().single()
                        val saved = answers.optJSONArray(question)
                        if (includeResult && saved?.length() == 1 && saved.optInt(0, -1) in 0..2) true to answers else null
                    }
                    204 -> if (includeResult) null else true to null
                    400, 401, 403, 404, 410, 422 -> false to null
                    // An optimistic concurrency conflict or temporary outage can be retried.
                    else -> null
                }
            } catch (_: IOException) {
                null
            } catch (_: org.json.JSONException) {
                null
            } finally {
                connection.disconnect()
            }
        }

        fun endpoint(context: Context, baseUrl: String, session: JSONObject): String {
            val root = URI(baseUrl.trimEnd('/'))
            val debug = (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
            val localDebug = debug && root.scheme == "http" &&
                root.host in setOf("10.0.2.2", "127.0.0.1", "localhost")
            require((root.scheme == "https" || localDebug) && root.host != null &&
                root.userInfo == null && root.query == null && root.fragment == null) {
                "Study notification progress requires a secure API connection."
            }
            val plan = UUID.fromString(session.getString("planId"))
            val id = UUID.fromString(session.getString("id"))
            return "$root/study-plans/$plan/sessions/$id/notification-progress"
        }

        fun schedule(context: Context) {
            val scheduler = context.getSystemService(JobScheduler::class.java)
            val debug = (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
            val usesReverse = debug && StudyAlarms.queued(context).any {
                val uri = android.net.Uri.parse(it.optString("endpoint"))
                uri.scheme == "http" && uri.port == 8000 &&
                    uri.host in setOf("127.0.0.1", "localhost")
            }
            // A USB reverse connection can work with Wi-Fi and mobile data off.
            // Hosted requests still wait for an Android network.
            val requiredNetwork = if (usesReverse) JobInfo.NETWORK_TYPE_NONE else JobInfo.NETWORK_TYPE_ANY
            @Suppress("DEPRECATION")
            if (scheduler.allPendingJobs.any { it.id == JOB_ID && it.networkType == requiredNetwork }) return
            val job = JobInfo.Builder(JOB_ID, ComponentName(context, StudyProgressSync::class.java))
                .setRequiredNetworkType(requiredNetwork)
                .setPersisted(true)
                .setBackoffCriteria(30_000, JobInfo.BACKOFF_POLICY_EXPONENTIAL)
                .apply { if (usesReverse) setMinimumLatency(100) }
                .build()
            scheduler.schedule(job)
        }

        fun cancel(context: Context) = context.getSystemService(JobScheduler::class.java).cancel(JOB_ID)
    }
}
