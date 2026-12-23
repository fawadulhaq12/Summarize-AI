package com.summarizeai.summarizeai

import androidx.annotation.NonNull
import android.Manifest
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugins.GeneratedPluginRegistrant
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    private var reminderChannel: MethodChannel? = null
    private var taskReminderChannel: MethodChannel? = null
    private var permissionResult: MethodChannel.Result? = null
    private var permissionCheck: (() -> Boolean)? = null
    private val studyProgressListener = SharedPreferences.OnSharedPreferenceChangeListener { _, key ->
        if (key == StudyAlarms.QUIZ_SAVED) reminderChannel?.invokeMethod("quizSaved", null)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        StudyAlarms.preferences(this).unregisterOnSharedPreferenceChangeListener(studyProgressListener)
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        rememberTap(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        rememberTap(intent)
        super.onNewIntent(intent)
        reminderChannel?.invokeMethod("tapAvailable", null)
        taskReminderChannel?.invokeMethod("tapAvailable", null)
    }

    private fun rememberTap(intent: Intent?) {
        if (intent != null && (intent.action == TaskAlarms.TAP || intent.action == TaskAlarms.COMPLETE_TAP)) {
            val owner = intent.getStringExtra("owner")
            val task = intent.data?.lastPathSegment
            if (owner != null && task != null) TaskAlarms.rememberTap(this, owner, task, intent.action == TaskAlarms.COMPLETE_TAP, intent.getLongExtra("at", -1))
            intent.action = null
            intent.data = null
            return
        }
        if (intent?.action != StudyAlarms.TAP) return
        val plan = intent.getStringExtra("planId") ?: return
        val session = intent.getStringExtra("sessionId") ?: return
        val question = intent.getStringExtra("questionId")?.takeIf { it.isNotEmpty() }
        val pending = if (question == null) "$plan/$session" else "$plan/$session/$question"
        StudyAlarms.preferences(this).edit().putString("pending", pending).commit()
        intent.action = null
        intent.data = null
    }

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        GeneratedPluginRegistrant.registerWith(flutterEngine)
        reminderChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "summarizeai/study_reminders")
        StudyAlarms.preferences(this).registerOnSharedPreferenceChangeListener(studyProgressListener)
        reminderChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "timezone" -> result.success(TimeZone.getDefault().id)
                "pendingTap" -> result.success(StudyAlarms.preferences(this).getString("pending", null))
                "ackTap" -> {
                    val prefs = StudyAlarms.preferences(this)
                    if (prefs.getString("pending", null) == call.arguments) prefs.edit().remove("pending").commit()
                    result.success(null)
                }
                "permission" -> {
                    StudyAlarms.ensureChannel(this)
                    requestReminderPermission(result) { StudyAlarms.allowed(this) }
                }
                "studyOwner" -> try {
                    StudyAlarms.setOwner(this, call.arguments<String>())
                    result.success(null)
                } catch (error: Exception) {
                    result.error("STUDY_ACCOUNT_FAILED", "Android could not update the reminder account.", null)
                }
                "replace" -> try {
                    val baseUrl = requireNotNull(call.argument<String>("baseUrl"))
                    val sessions = requireNotNull(call.argument<List<Map<String, Any>>>("sessions"))
                    StudyAlarms.replace(this, baseUrl, sessions)
                    result.success(null)
                } catch (error: Exception) {
                    result.error("SCHEDULE_FAILED", "Android could not register study notifications.", null)
                }
                "fixturePreview" -> try {
                    StudyAlarms.showFixturePreviews(this)
                    result.success(null)
                } catch (_: Exception) {
                    result.error("PREVIEW_FAILED", "Android could not show the debug fixture notifications.", null)
                }
                else -> result.notImplemented()
            }
        }
        taskReminderChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "summarizeai/task_reminders")
        taskReminderChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "permission" -> {
                    TaskAlarms.ensureChannel(this)
                    requestReminderPermission(result) { TaskAlarms.allowed(this) }
                }
                "sync" -> try {
                    TaskAlarms.sync(this, call.argument<String>("owner"), call.argument<List<Map<String, Any>>>("tasks"))
                    result.success(null)
                } catch (_: Exception) {
                    result.error("TASK_REMINDERS_FAILED", "Android could not register task reminders.", null)
                }
                "consumeTap" -> result.success(TaskAlarms.consumeTap(this, call.arguments<String>()))
                "history" -> result.success(TaskAlarms.inboxHistory(this, call.arguments<String>()))
                else -> result.notImplemented()
            }
        }
    }

    private fun requestReminderPermission(result: MethodChannel.Result, allowed: () -> Boolean) {
        if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            if (permissionResult != null) {
                result.error("PERMISSION_PENDING", "A permission request is already open.", null)
            } else {
                permissionResult = result
                permissionCheck = allowed
                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 602)
            }
        } else {
            result.success(allowed())
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 602) {
            permissionResult?.success(permissionCheck?.invoke() == true)
            permissionResult = null
            permissionCheck = null
        }
    }
}
