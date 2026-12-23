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

    @Test fun testFourOptionQuizRequiresFullQuizInterface() {
        val quiz = session("quiz", quizItem("q1", listOf(2)))
        assertNull(StudyNotification.apply(quiz, "choose2"))
        assertNull(StudyNotification.apply(quiz, "groupCD"))
        assertEquals(0, StudyNotification.progress(quiz).getJSONObject("answers").length())
    }

    @Test fun testThreeOptionQuizAcceptsEachIndependentAnswerOnce() {
        for (index in 0..2) {
            val quiz = session("quiz", quizItem("q1", listOf(2))
                .put("options", JSONArray(listOf("Charge flow", "Voltage", "Resistance"))))
            assertTrue(StudyNotification.directQuiz(quiz))
            assertNull(StudyNotification.apply(quiz, "choose3"))
            assertTrue(StudyNotification.apply(quiz, "choose$index")!!.recordProgress)
            assertNull(StudyNotification.apply(quiz, "choose$index"))
            assertEquals(index, StudyNotification.progress(quiz).getJSONObject("answers").getJSONArray("q1").getInt(0))
        }
    }

    @Test fun testTwoOptionQuizSelectsAndAdvancesWithoutDuplicateAnswers() {
        val quiz = session("quiz",
            quizItem("q1", listOf(1)).put("options", JSONArray(listOf("True", "False"))),
            quizItem("q2", listOf(0)).put("options", JSONArray(listOf("True", "False"))))
        assertTrue(StudyNotification.apply(quiz, "choose1")!!.recordProgress)
        assertNull(StudyNotification.apply(quiz, "choose1"))
        assertEquals(1, StudyNotification.progress(quiz).getJSONObject("answers").getJSONArray("q1").getInt(0))
        assertFalse(StudyNotification.apply(quiz, "advance")!!.recordProgress)
        assertTrue(StudyNotification.apply(quiz, "choose0")!!.recordProgress)
        assertNotNull(StudyNotification.apply(quiz, "finish"))
        assertTrue(quiz.getJSONObject("state").getBoolean("complete"))
        assertEquals(2, StudyNotification.progress(quiz).getJSONObject("answers").length())
    }

    @Test fun testMultipleAnswersRequireFullQuizInterface() {
        val quiz = session("quiz", quizItem("q1", listOf(0, 2)), multiple = true)
        assertNull(StudyNotification.apply(quiz, "groupAB"))
        assertNull(StudyNotification.apply(quiz, "choose0"))
        assertNull(StudyNotification.apply(quiz, "choose2"))
        assertEquals(0, StudyNotification.progress(quiz).getJSONObject("answers").length())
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
