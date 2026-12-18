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
                val submitted = upload(entry)
                if (submitted != null && !Thread.currentThread().isInterrupted) {
                    StudyAlarms.acknowledge(this, entry.getString("version"), submitted)
                }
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

    private fun upload(entry: JSONObject): Boolean? {
        val connection = URL(entry.getString("endpoint")).openConnection() as HttpURLConnection
        return try {
            val data = entry.getJSONObject("payload").toString().toByteArray(Charsets.UTF_8)
            connection.requestMethod = "PUT"
            connection.instanceFollowRedirects = false
            connection.connectTimeout = 8_000
            connection.readTimeout = 8_000
            connection.doOutput = true
            connection.setRequestProperty("Content-Type", "application/json")
            connection.setRequestProperty("X-Study-Progress-Grant", entry.getString("grant"))
            connection.setFixedLengthStreamingMode(data.size)
            connection.outputStream.use { it.write(data) }
            when (connection.responseCode) {
                204 -> true
                400, 401, 403, 404, 410, 422 -> false
                // An optimistic concurrency conflict or temporary outage can be retried.
                else -> null
            }
        } catch (_: IOException) {
            null
        } finally {
            connection.disconnect()
        }
    }

    companion object {
        private const val JOB_ID = 87341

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
            if (scheduler.allPendingJobs.any { it.id == JOB_ID }) return
            val job = JobInfo.Builder(JOB_ID, ComponentName(context, StudyProgressSync::class.java))
                .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                .setPersisted(true)
                .setBackoffCriteria(30_000, JobInfo.BACKOFF_POLICY_EXPONENTIAL)
                .build()
            scheduler.schedule(job)
        }

        fun cancel(context: Context) = context.getSystemService(JobScheduler::class.java).cancel(JOB_ID)
    }
}
