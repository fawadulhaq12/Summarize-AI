package com.summarizeai.summarizeai

import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Test

class StudyNotificationTest {
    private fun session(mode: String, vararg items: JSONObject, multiple: Boolean = false): JSONObject {
        val session = JSONObject().put("mode", mode).put("material", JSONObject()
            .put("items", JSONArray(items.toList())).put("multipleAnswers", multiple))
        return session.put("state", StudyNotification.initialState(session))
    }

    private fun quizItem(id: String, correct: List<Int>) = JSONObject().put("id", id)
        .put("question", "Which option describes electric current?")
        .put("options", JSONArray(listOf("A concept", "Another concept", "Charge flow", "Resistance")))
        .put("correct", JSONArray(correct)).put("explanation", "Current describes charge flow.")

    @Test fun testClickableQuizSelectsAndAdvancesWithoutDuplicateAnswers() {
        val quiz = session("quiz", quizItem("q1", listOf(2)), quizItem("q2", listOf(1)))
        assertNull(StudyNotification.apply(quiz, "choose2"))
        assertFalse(StudyNotification.apply(quiz, "groupCD")!!.recordProgress)
        assertTrue(StudyNotification.apply(quiz, "choose2")!!.recordProgress)
        assertNull(StudyNotification.apply(quiz, "choose2"))
        assertEquals(2, StudyNotification.progress(quiz).getJSONObject("answers").getJSONArray("q1").getInt(0))
        assertFalse(StudyNotification.apply(quiz, "advance")!!.recordProgress)
        assertNotNull(StudyNotification.apply(quiz, "groupAB"))
        assertTrue(StudyNotification.apply(quiz, "choose0")!!.recordProgress)
        assertNotNull(StudyNotification.apply(quiz, "finish"))
        assertTrue(quiz.getJSONObject("state").getBoolean("complete"))
        assertEquals(2, StudyNotification.progress(quiz).getJSONObject("answers").length())
    }

    @Test fun testMultipleAnswersWaitForExplicitSubmission() {
        val quiz = session("quiz", quizItem("q1", listOf(0, 2)), multiple = true)
        assertNotNull(StudyNotification.apply(quiz, "groupAB"))
        assertFalse(StudyNotification.apply(quiz, "choose0")!!.recordProgress)
        assertNotNull(StudyNotification.apply(quiz, "groupCD"))
        assertFalse(StudyNotification.apply(quiz, "choose2")!!.recordProgress)
        assertEquals(0, StudyNotification.progress(quiz).getJSONObject("answers").length())
        assertTrue(StudyNotification.apply(quiz, "submitChoices")!!.recordProgress)
        assertEquals("[0,2]", StudyNotification.progress(quiz).getJSONObject("answers").getJSONArray("q1").toString())
    }

    @Test fun testFlashcardAndSummaryCannotCompleteBeforeRevealingOrReading() {
        val flash = session("flashcards", JSONObject().put("id", "f1").put("front", "Current?").put("back", "Charge flow"))
        assertNull(StudyNotification.apply(flash, "review"))
        assertNotNull(StudyNotification.apply(flash, "reveal"))
        assertTrue(StudyNotification.apply(flash, "review")!!.recordProgress)
        assertTrue(flash.getJSONObject("state").getBoolean("complete"))
        val summary = session("summary", JSONObject().put("id", "s1").put("title", "Current")
            .put("paragraphs", JSONArray(listOf("Charge flow. ".repeat(100)))))
        assertNull(StudyNotification.apply(summary, "complete"))
        repeat(10) { if (StudyNotification.apply(summary, "nextPage") == null) return@repeat }
        assertTrue(StudyNotification.apply(summary, "complete")!!.recordProgress)
    }
}
