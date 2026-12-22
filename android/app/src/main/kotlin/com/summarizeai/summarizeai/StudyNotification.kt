package com.summarizeai.summarizeai

import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

internal object StudyNotification {
    private const val PAGE_LIMIT = 420
    // The standard Android expanded notification exposes at most three actions.
    private const val MAX_VISIBLE_ACTIONS = 3

    private data class Action(val id: String, val label: String)
    private data class Content(val text: String, val note: String, val actions: List<Action>)
    data class Change(val recordProgress: Boolean)

    private fun material(session: JSONObject) = session.getJSONObject("material")
    private fun state(session: JSONObject) = session.getJSONObject("state")
    private fun items(session: JSONObject) = material(session).getJSONArray("items").objects()
    private fun choices(array: JSONArray) = (0 until array.length()).map { array.getInt(it) }

    fun directQuiz(session: JSONObject): Boolean {
        if (session.getString("mode") != "quiz" || material(session).optBoolean("multipleAnswers")) return false
        return items(session).singleOrNull()?.getJSONArray("options")?.length() == MAX_VISIBLE_ACTIONS
    }

    fun initialState(session: JSONObject): JSONObject {
        val saved = material(session).optJSONObject("progress")
        val state = JSONObject()
            .put("version", 0)
            .put("index", 0)
            .put("page", 0)
            .put("answers", saved?.optJSONObject("answers") ?: JSONObject())
            .put("reviewed", saved?.optJSONArray("reviewed") ?: JSONArray())
        val next = remaining(session, state)
        if (next < 0) state.put("complete", true) else state.put("index", next)
        return state
    }

    private fun remaining(session: JSONObject, state: JSONObject, except: String? = null): Int {
        val reviewed = state.getJSONArray("reviewed")
        val reviewedIds = (0 until reviewed.length()).map { reviewed.getString(it) }.toSet()
        val answers = state.getJSONObject("answers")
        return items(session).indexOfFirst {
            val id = it.getString("id")
            id != except && !answers.has(id) && id !in reviewedIds
        }
    }

    fun progress(session: JSONObject): JSONObject {
        val state = state(session)
        return JSONObject().put("answers", state.getJSONObject("answers"))
            .put("reviewed", state.getJSONArray("reviewed"))
    }

    // Prefer paragraph or sentence boundaries. A single long sentence can still
    // be read in full across multiple native expanded notifications of the same ID.
    private fun pages(text: String): List<String> {
        val result = mutableListOf<String>()
        var rest = text.trim()
        while (rest.length > PAGE_LIMIT) {
            val prefix = rest.take(PAGE_LIMIT + 1)
            val breaks = listOf(prefix.lastIndexOf('\n'), prefix.lastIndexOf(". ") + 1)
            val cut = breaks.maxOrNull()?.takeIf { it >= PAGE_LIMIT / 2 }
                ?: prefix.lastIndexOf(' ').takeIf { it >= PAGE_LIMIT / 2 }
                ?: if (rest[PAGE_LIMIT - 1].isHighSurrogate()) PAGE_LIMIT - 1 else PAGE_LIMIT
            result.add(rest.take(cut).trimEnd())
            rest = rest.drop(cut).trimStart()
        }
        result.add(rest)
        return result
    }

    private fun quizScore(session: JSONObject, state: JSONObject): Int {
        val answers = state.getJSONObject("answers")
        return items(session).count { item ->
            val reply = answers.optJSONArray(item.getString("id"))
            reply != null && choices(reply).toSet() == choices(item.getJSONArray("correct")).toSet()
        }
    }

    private fun content(session: JSONObject): Content {
        val mode = session.getString("mode")
        val state = state(session)
        val items = items(session)
        val index = state.getInt("index")
        val item = items[index]
        val id = item.getString("id")
        val step = "${index + 1}/${items.size}"
        if (directQuiz(session) && !session.optBoolean("preview")) {
            val options = item.getJSONArray("options")
            fun option(index: Int) = "${'A' + index}. ${options.getString(index)}"
            when (state.optString("syncStatus")) {
                "pending" -> return Content("Saving your answer…", "Study reminder", emptyList())
                "rejected" -> return Content("Couldn’t save from this notification. Open the quiz to check or try again.",
                    "Study reminder", listOf(Action("openQuiz", "Open Quiz")))
                "confirmed" -> {
                    val answer = state.getJSONObject("answers").getJSONArray(id).getInt(0)
                    val correct = item.getJSONArray("correct").getInt(0)
                    val text = buildString {
                        append("Your answer: ${option(answer)}")
                        if (answer != correct) append("\n\nCorrect answer: ${option(correct)}")
                        append("\n\nAnswer saved successfully.")
                    }
                    val title = if (answer == correct) "✓ Correct answer!" else "✗ Incorrect answer"
                    return Content(text, title, emptyList())
                }
            }
        }
        if (state.optBoolean("complete")) {
            val text = if (mode == "quiz") {
                "Score: ${quizScore(session, state)} of ${items.size}."
            } else if (mode == "summary") "Summary marked as read." else "Material marked as reviewed."
            return Content(text, "Session complete", emptyList())
        }

        val (text, label, finalAction) = when (mode) {
            "flashcards" -> if (state.optBoolean("revealed")) {
                val next = if (remaining(session, state, except = id) < 0) {
                    Action("review", "Mark as Reviewed")
                } else Action("review", "Next Card")
                Triple(item.getString("back"), "Card $step · Answer", next)
            } else {
                Triple(item.getString("front"), "Card $step", Action("reveal", "Reveal Answer"))
            }
            "quiz" -> {
                val options = item.getJSONArray("options")
                val answered = state.getJSONObject("answers").optJSONArray(id)
                if (answered == null) {
                    val question = buildString {
                        append(item.getString("question"))
                        append("\n\n")
                        append((0 until options.length()).joinToString("\n") { "${'A' + it}. ${options.getString(it)}" })
                    }
                    Triple(question, "Question $step", Action("choices", "Choose answer"))
                } else {
                    val correct = choices(item.getJSONArray("correct"))
                    val feedback = if (choices(answered).toSet() == correct.toSet()) "Correct." else "Incorrect."
                    val correctOptions = correct.sorted().joinToString("\n") { "${'A' + it}. ${options.getString(it)}" }
                    val done = remaining(session, state) < 0
                    val score = " Score: ${quizScore(session, state)} of ${items.size}."
                    val response = "$feedback$score\n\nCorrect answer:\n$correctOptions\n\n${item.getString("explanation")}"
                    Triple(response, "Question $step · Feedback",
                        if (done) Action("finish", "Done") else Action("advance", "Next Question"))
                }
            }
            "summary" -> Triple(items.joinToString("\n\n") {
                val paragraphs = it.getJSONArray("paragraphs")
                it.getString("title") + "\n\n" +
                    (0 until paragraphs.length()).joinToString("\n\n") { i -> paragraphs.getString(i) }
            }, "Revision summary", Action("complete", "Mark as Read"))
            else -> Triple(items.mapIndexed { position, point ->
                "${position + 1}. ${point.getString("point")}"
            }.joinToString("\n\n"), "Key points", Action("complete", "Mark as Reviewed"))
        }

        val pages = if (finalAction.id == "choices") listOf(text) else pages(text)
        val page = state.getInt("page").coerceIn(0, pages.lastIndex)
        val actions = buildList {
            val answerControls = if (finalAction.id == "choices" && page == pages.lastIndex) quizActions(session, item) else emptyList()
            if (page > 0 && answerControls.size < 3) add(Action("previousPage", "Previous Part"))
            if (page < pages.lastIndex) add(Action("nextPage", "Next Part"))
            else if (answerControls.isNotEmpty()) addAll(answerControls)
            else add(finalAction)
        }
        val note = if (pages.size == 1) label else "$label · Part ${page + 1}/${pages.size}"
        return Content(pages[page], note, actions)
    }

    private fun quizActions(session: JSONObject, item: JSONObject): List<Action> {
        val count = item.getJSONArray("options").length()
        if (count > MAX_VISIBLE_ACTIONS || material(session).optBoolean("multipleAnswers")) {
            return listOf(Action("openQuiz", "Open Quiz"))
        }
        return (0 until count).map { Action("choose$it", ('A' + it).toString()) }
    }

    fun apply(session: JSONObject, action: String): Change? {
        if (content(session).actions.none { it.id == action }) return null
        val state = state(session)
        val items = items(session)
        val item = items[state.getInt("index")]
        val currentPage = state.getInt("page")
        return when (action) {
            "nextPage", "previousPage" -> {
                state.put("page", currentPage + if (action == "nextPage") 1 else -1)
                Change(false)
            }
            "reveal" -> {
                state.put("revealed", true).put("page", 0)
                Change(false)
            }
            "review" -> {
                state.getJSONArray("reviewed").put(item.getString("id"))
                advance(session, state)
                Change(true)
            }
            "complete" -> {
                state.put("reviewed", JSONArray(items.map { it.getString("id") })).put("complete", true)
                Change(true)
            }
            "choose0", "choose1", "choose2", "choose3" -> {
                val index = action.last().digitToInt()
                state.getJSONObject("answers").put(item.getString("id"), JSONArray(listOf(index)))
                state.remove("choiceGroup")
                state.remove("selected")
                state.put("page", 0)
                Change(true)
            }
            "advance", "finish" -> {
                advance(session, state)
                Change(false)
            }
            else -> null
        }
    }

    private fun advance(session: JSONObject, state: JSONObject) {
        val next = remaining(session, state)
        state.put("page", 0).put("revealed", false)
        if (next < 0) state.put("complete", true) else state.put("index", next)
    }

    fun post(context: Context, session: JSONObject) {
        val id = session.getString("id")
        val state = state(session)
        val content = content(session)
        val direct = directQuiz(session) && !session.optBoolean("preview")
        val confirmed = direct && state.optString("syncStatus") == "confirmed"
        val syncNote = when (state.optString("syncStatus")) {
            "pending" -> if (direct) "Study reminder · Sync pending" else "${content.note} · Saved on phone, sync pending"
            "rejected" -> if (direct) "Study reminder" else "${content.note} · Saved on phone, could not sync"
            else -> if (direct) "Study reminder" else content.note
        }
        val tap = Intent(context, MainActivity::class.java).apply {
            action = StudyAlarms.TAP
            data = Uri.parse("summarizeai://study-tap/$id")
            putExtra("planId", session.getString("planId"))
            putExtra("sessionId", session.optString("originalId", id))
            if (session.getString("mode") == "quiz") {
                items(session).getOrNull(state.getInt("index"))?.optString("id")
                    ?.takeIf { it.isNotEmpty() }?.let { putExtra("questionId", it) }
            }
            flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val pending = PendingIntent.getActivity(context, 0, tap,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(context, StudyAlarms.CHANNEL)
        } else Notification.Builder(context).setPriority(Notification.PRIORITY_HIGH)
        @Suppress("DEPRECATION")
        val locked = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, StudyAlarms.CHANNEL)
            else Notification.Builder(context)
        val publicVersion = locked.setSmallIcon(android.R.drawable.ic_popup_reminder)
            .setContentTitle("Study reminder")
            .setContentText("Unlock to view your study material.")
            .build()
        builder.setSmallIcon(android.R.drawable.ic_popup_reminder)
            .setContentTitle(when {
                confirmed -> content.note
                direct -> "Quiz · ${session.getString("title")}"
                else -> session.getString("title")
            })
            .setContentText(content.text)
            .setStyle(Notification.BigTextStyle().bigText(content.text).setSummaryText(syncNote))
            .setSubText(syncNote)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setPublicVersion(publicVersion)
            .setContentIntent(pending)
            .setOnlyAlertOnce(true)
            .setAutoCancel(true)
        if (Build.VERSION.SDK_INT >= 26) {
            builder.setTimeoutAfter((session.getLong("expiresAt") - System.currentTimeMillis()).coerceAtLeast(1))
        }
        for (action in content.actions) {
            if (action.id == "openQuiz") {
                builder.addAction(Notification.Action.Builder(null, action.label, pending).build())
                continue
            }
            val intent = Intent(context, StudyReminderReceiver::class.java).apply {
                this.action = StudyAlarms.INTERACT
                data = Uri.parse("summarizeai://study-action/$id/${session.getLong("at")}/${state.getInt("version")}/${action.id}")
            }
            val operation = PendingIntent.getBroadcast(context, 0, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            val button = Notification.Action.Builder(null, action.label, operation)
            if (Build.VERSION.SDK_INT >= 31) button.setAuthenticationRequired(true)
            builder.addAction(button.build())
        }
        context.getSystemService(NotificationManager::class.java).notify(id, 0, builder.build())
    }
}
