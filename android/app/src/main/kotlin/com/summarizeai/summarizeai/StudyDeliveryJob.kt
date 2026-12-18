package com.summarizeai.summarizeai

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.os.PersistableBundle
import android.os.Handler
import android.os.Looper
import android.util.Log

/** A persisted, connectivity-independent second route to the same deduplicated delivery. */
class StudyDeliveryJob : JobService() {
    private var worker: Thread? = null
    override fun onStartJob(params: JobParameters): Boolean {
        worker = Thread {
            try { StudyAlarms.dispatchDue(this, true) }
            finally {
                val completed = Thread.currentThread()
                Handler(Looper.getMainLooper()).post {
                    if (worker === completed) { worker = null; jobFinished(params, false) }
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
        private const val ID = 87342

        fun schedule(context: Context, at: Long, deadline: Long) {
            val scheduler = context.getSystemService(JobScheduler::class.java)
            if (scheduler.getPendingJob(ID)?.extras?.getLong("at") == at) return
            val now = System.currentTimeMillis()
            val extras = PersistableBundle().apply { putLong("at", at) }
            val job = JobInfo.Builder(ID, ComponentName(context, StudyDeliveryJob::class.java))
                .setPersisted(true)
                .setMinimumLatency((at - now).coerceAtLeast(0))
                .setOverrideDeadline((deadline - now - 1000).coerceAtLeast(0))
                .setExtras(extras)
                .build()
            // The exact/inexact AlarmManager wake-up is already registered. A
            // temporary JobScheduler rejection must not roll back that alarm.
            try {
                if (scheduler.schedule(job) != JobScheduler.RESULT_SUCCESS) {
                    Log.w("StudyDeliveryJob", "Study delivery recovery registration was rejected")
                }
            } catch (error: IllegalStateException) {
                Log.w("StudyDeliveryJob", "Study delivery recovery registration temporarily unavailable")
            }
        }

        fun cancel(context: Context) = context.getSystemService(JobScheduler::class.java).cancel(ID)
    }
}
