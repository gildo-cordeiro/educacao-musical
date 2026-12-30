package br.com.escolamusica.api.lessons

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.ScheduleTestData
import br.com.escolamusica.api.ScheduleTestData.unique
import br.com.escolamusica.api.shared.time.TimeConfig
import com.jayway.jsonpath.JsonPath
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.delete
import org.springframework.test.web.servlet.get
import org.springframework.test.web.servlet.post
import org.springframework.test.web.servlet.put
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.ZoneId
import java.util.UUID

class LessonWriteTest : ApiTestBase() {

    private val today: LocalDate = LocalDate.now(ZoneId.of(TimeConfig.SCHOOL_ZONE))
    private val pastMonday: LocalDate = today.minusDays(14).with(DayOfWeek.MONDAY)
    private val futureMonday: LocalDate = today.plusDays(8).with(DayOfWeek.MONDAY)
    private val futureTuesday: LocalDate = futureMonday.plusDays(1)

    private fun get(user: UUID, from: LocalDate, to: LocalDate = from): ResultActionsDsl = mockMvc.get("/lessons?from=$from&to=$to") {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    private fun send(method: String, user: UUID, path: String, json: String? = null): ResultActionsDsl {
        val auth = "Bearer ${token(sub = user)}"
        return when (method) {
            "post" -> mockMvc.post(path) { header("Authorization", auth); contentType = MediaType.APPLICATION_JSON; content = json }
            "put" -> mockMvc.put(path) { header("Authorization", auth); contentType = MediaType.APPLICATION_JSON; content = json }
            else -> mockMvc.delete(path) { header("Authorization", auth) }
        }
    }

    private class Setup(val teacher: Long, val room: Long, val slot: Long, val student: Long, val studentName: String)

    private fun setup(weekday: Int, start: String, teacherLogin: UUID? = TEACHER): Setup {
        val teacher = if (teacherLogin != null) ScheduleTestData.teacherOf(jdbc, teacherLogin) else ScheduleTestData.teacher(jdbc, unique("Prof"))
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val plan = ScheduleTestData.plan(jdbc, unique("Plano"), 1)
        val slot = ScheduleTestData.slot(jdbc, teacher, room, weekday, start)
        val name = unique("Aluno")
        val student = ScheduleTestData.student(jdbc, name)
        val enrollment = ScheduleTestData.enroll(jdbc, student, teacher, plan, slot)
        jdbc.sql("update enrollments set start_date = current_date - 60, created_at = now() - interval '60 days' where id = :e").param("e", enrollment).update()
        return Setup(teacher, room, slot, student, name)
    }

    private fun lessonOf(slot: Long, date: LocalDate): Long {
        get(OWNER, date)
        return jdbc.sql("select id from lessons where slot_id = :s and date = :d").param("s", slot).param("d", date).query(Long::class.java).single()
    }

    private fun status(lesson: Long): String =
        jdbc.sql("select status::text from lessons where id = :l").param("l", lesson).query(String::class.java).single()

    private fun record(lesson: Long, student: Long, status: String) = """{"report":"Trabalhamos escalas","attendance":[{"studentId":$student,"status":"$status","note":"ok"}]}"""

    @Test
    fun `listing a period opens its days and returns lessons with their students`() {
        val s = setup(1, "10:00")
        val body = get(OWNER, pastMonday, pastMonday.plusDays(6)).andExpect { status { isOk() } }.andReturn().response.contentAsString
        val lesson = jdbc.sql("select id from lessons where slot_id = :s and date = :d").param("s", s.slot).param("d", pastMonday).query(Long::class.java).single()
        val names = JsonPath.read<List<String>>(body, "$.lessons[?(@.id == $lesson)].attendance[0].studentName")
        check(names == listOf(s.studentName)) { "unexpected students: $names" }
    }

    @Test
    fun `a teacher sees only their own lessons`() {
        val mine = setup(1, "11:00")
        val other = setup(1, "11:00", teacherLogin = OTHER_TEACHER)
        val body = get(TEACHER, pastMonday).andExpect { status { isOk() } }.andReturn().response.contentAsString
        val ids = JsonPath.read<List<Number>>(body, "$.lessons[*].id").map { it.toLong() }
        val myLesson = jdbc.sql("select id from lessons where slot_id = :s and date = :d").param("s", mine.slot).param("d", pastMonday).query(Long::class.java).single()
        val otherLesson = jdbc.sql("select id from lessons where slot_id = :s and date = :d").param("s", other.slot).param("d", pastMonday).query(Long::class.java).single()
        check(myLesson in ids) { "own lesson missing" }
        check(otherLesson !in ids) { "another teacher's lesson leaked" }
    }

    @Test
    fun `a period longer than a month or backwards is refused`() {
        get(OWNER, pastMonday, pastMonday.plusDays(40)).andExpect { status { isBadRequest() } }
        get(OWNER, pastMonday, pastMonday.minusDays(1)).andExpect { status { isBadRequest() } }
    }

    @Test
    fun `saving the record marks attendance and holds the lesson`() {
        val s = setup(1, "12:00")
        val lesson = lessonOf(s.slot, pastMonday)
        send("put", TEACHER, "/lessons/$lesson/record", record(lesson, s.student, "present")).andExpect { status { isOk() } }
        check(status(lesson) == "held")
        val saved = jdbc.sql("select status::text from attendance where lesson_id = :l and student_id = :s").param("l", lesson).param("s", s.student)
            .query(String::class.java).single()
        check(saved == "present")
        val report = jdbc.sql("select report from lessons where id = :l").param("l", lesson).query(String::class.java).single()
        check(report == "Trabalhamos escalas")
    }

    @Test
    fun `attendance cannot be marked before the day of the lesson`() {
        val s = setup(1, "13:00")
        val lesson = lessonOf(s.slot, futureMonday)
        send("put", OWNER, "/lessons/$lesson/record", record(lesson, s.student, "present")).andExpect { status { isUnprocessableEntity() } }
    }

    @Test
    fun `another teacher cannot record a lesson`() {
        val s = setup(1, "14:00")
        ScheduleTestData.teacherOf(jdbc, OTHER_TEACHER)
        val lesson = lessonOf(s.slot, pastMonday)
        send("put", OTHER_TEACHER, "/lessons/$lesson/record", record(lesson, s.student, "present")).andExpect { status { isNotFound() } }
        send("put", OWNER, "/lessons/99999999/record", """{"attendance":[]}""").andExpect { status { isNotFound() } }
    }

    @Test
    fun `an invalid attendance status is refused`() {
        val s = setup(1, "15:00")
        val lesson = lessonOf(s.slot, pastMonday)
        send("put", OWNER, "/lessons/$lesson/record", record(lesson, s.student, "talvez")).andExpect { status { isBadRequest() } }
    }

    @Test
    fun `only the owner cancels and restores a lesson`() {
        val s = setup(1, "16:00")
        val lesson = lessonOf(s.slot, futureMonday)
        send("put", TEACHER, "/lessons/$lesson/status", """{"cancelled":true}""").andExpect { status { isForbidden() } }
        send("put", OWNER, "/lessons/$lesson/status", """{"cancelled":true}""").andExpect { status { isOk() } }
        check(status(lesson) == "cancelled")
        send("put", OWNER, "/lessons/$lesson/status", """{"cancelled":false}""").andExpect { status { isOk() } }
        check(status(lesson) == "scheduled")
    }

    @Test
    fun `a missed lesson with makeup gets a makeup that can be moved and removed`() {
        val s = setup(1, "17:00")
        val lesson = lessonOf(s.slot, pastMonday)
        send("put", TEACHER, "/lessons/$lesson/record", record(lesson, s.student, "absent_makeup")).andExpect { status { isOk() } }
        val request = """{"studentId":${s.student},"date":"$futureTuesday","startTime":"09:00","roomId":${s.room}}"""
        val created = send("post", TEACHER, "/lessons/$lesson/makeup", request).andExpect { status { isCreated() } }.andReturn().response.contentAsString
        val makeup = JsonPath.read<Number>(created, "$.id").toLong()
        val listed = get(OWNER, futureTuesday).andReturn().response.contentAsString
        val makeupIds = JsonPath.read<List<Number>>(listed, "$.lessons[?(@.makeupForDate == '$pastMonday')].id").map { it.toLong() }
        check(makeup in makeupIds) { "makeup not listed: $makeupIds" }
        val original = JsonPath.read<List<Number>>(get(OWNER, pastMonday).andReturn().response.contentAsString, "$.lessons[?(@.id == $lesson)].attendance[0].makeup.lessonId")
        check(original.map { it.toLong() } == listOf(makeup)) { "makeup missing on the missed lesson: $original" }
        val moved = """{"studentId":${s.student},"date":"$futureTuesday","startTime":"10:00","roomId":${s.room}}"""
        send("post", OWNER, "/lessons/$lesson/makeup", moved).andExpect { status { isCreated() } }
        send("delete", OWNER, "/lessons/$lesson/makeup/${s.student}").andExpect { status { isNoContent() } }
        check(jdbc.sql("select count(*) from lessons where makeup_for_id = :l").param("l", lesson).query(Long::class.java).single() == 0L)
        send("delete", OWNER, "/lessons/$lesson/makeup/${s.student}").andExpect { status { isUnprocessableEntity() } }
    }

    @Test
    fun `a makeup needs a missed lesson and another teacher cannot schedule it`() {
        val s = setup(1, "18:00")
        ScheduleTestData.teacherOf(jdbc, OTHER_TEACHER)
        val lesson = lessonOf(s.slot, pastMonday)
        val request = """{"studentId":${s.student},"date":"$futureTuesday","startTime":"09:00","roomId":${s.room}}"""
        send("post", OWNER, "/lessons/$lesson/makeup", request).andExpect { status { isUnprocessableEntity() } }
        send("post", OTHER_TEACHER, "/lessons/$lesson/makeup", request).andExpect { status { isNotFound() } }
        send("post", OWNER, "/lessons/$lesson/makeup", """{"studentId":${s.student},"date":"amanhã","startTime":"09:00","roomId":${s.room}}""")
            .andExpect { status { isBadRequest() } }
    }

    @Test
    fun `the owner marks and unmarks a holiday and a teacher cannot`() {
        val day = today.plusDays(200)
        send("put", TEACHER, "/holidays/$day", """{"name":"Natal"}""").andExpect { status { isForbidden() } }
        send("put", OWNER, "/holidays/$day", """{"name":"Natal"}""").andExpect { status { isNoContent() } }
        send("put", OWNER, "/holidays/$day", """{"name":"  "}""").andExpect { status { isNoContent() } }
        check(jdbc.sql("select count(*) from holidays where date = :d and name is null").param("d", day).query(Long::class.java).single() == 1L)
        val listed = get(OWNER, day).andReturn().response.contentAsString
        check(JsonPath.read<List<String>>(listed, "$.holidays[*].date") == listOf(day.toString()))
        send("delete", TEACHER, "/holidays/$day").andExpect { status { isForbidden() } }
        send("delete", OWNER, "/holidays/$day").andExpect { status { isNoContent() } }
        send("delete", OWNER, "/holidays/$day").andExpect { status { isNotFound() } }
    }
}
