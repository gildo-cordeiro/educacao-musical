package br.com.escolamusica.api.students

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.ScheduleTestData
import br.com.escolamusica.api.ScheduleTestData.unique
import br.com.escolamusica.api.shared.time.TimeConfig
import com.jayway.jsonpath.JsonPath
import org.junit.jupiter.api.Test
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.get
import java.time.LocalDate
import java.time.ZoneId
import java.util.UUID

private val nextHour = java.util.concurrent.atomic.AtomicInteger()

class StudentLessonsTest : ApiTestBase() {

    private val today: LocalDate = LocalDate.now(ZoneId.of(TimeConfig.SCHOOL_ZONE))

    private class Setup(val student: Long, val teacher: Long, val room: Long, val slot: Long)

    private fun get(user: UUID, student: Long): ResultActionsDsl = mockMvc.get("/students/$student/lessons") {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    private fun setup(): Setup {
        val teacher = ScheduleTestData.teacherOf(jdbc, TEACHER)
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val plan = ScheduleTestData.plan(jdbc, unique("Plano"), 1)
        val slot = ScheduleTestData.slot(jdbc, teacher, room, 6, "%02d:00".format(1 + 2 * nextHour.getAndIncrement()))
        val student = ScheduleTestData.student(jdbc, unique("Aluno"))
        ScheduleTestData.enroll(jdbc, student, teacher, plan, slot)
        return Setup(student, teacher, room, slot)
    }

    private fun lesson(s: Setup, date: LocalDate, status: String, report: String?, attendance: String, note: String?, makeupFor: Long? = null): Long {
        val lesson = jdbc.sql(
            """
            insert into lessons (slot_id, date, teacher_id, room_id, start_time, duration_min, status, report, makeup_for_id)
            values (:slot, :date, :teacher, :room, (select start_time from slots where id = :slot), 60, cast(:status as lesson_status), :report, :makeupFor) returning id
            """,
        )
            .param("slot", s.slot).param("date", date).param("teacher", s.teacher).param("room", s.room)
            .param("status", status).param("report", report).param("makeupFor", makeupFor).query(Long::class.java).single()
        jdbc.sql("insert into attendance (lesson_id, student_id, status, note) values (:l, :s, cast(:a as attendance_status), :n)")
            .param("l", lesson).param("s", s.student).param("a", attendance).param("n", note).update()
        return lesson
    }

    @Test
    fun `the owner and the student's teacher read the past lessons with report and attendance`() {
        val s = setup()
        lesson(s, today.minusDays(14), "held", "Trabalhamos escalas", "present", null)
        lesson(s, today.minusDays(7), "held", null, "absent", "Avisou que estava doente")
        lesson(s, today.plusDays(7), "scheduled", null, "present", null)
        for (user in listOf(OWNER, TEACHER)) {
            val body = get(user, s.student).andExpect { status { isOk() } }.andReturn().response.contentAsString
            val dates = JsonPath.read<List<String>>(body, "$.lessons[*].date")
            check(dates == listOf(today.minusDays(7).toString(), today.minusDays(14).toString())) { "dates were $dates" }
            check(JsonPath.read<List<String>>(body, "$.lessons[*].attendance") == listOf("absent", "present"))
            check(JsonPath.read<String>(body, "$.lessons[1].report") == "Trabalhamos escalas")
            check(JsonPath.read<String>(body, "$.lessons[0].note") == "Avisou que estava doente")
        }
    }

    @Test
    fun `a lesson that replaces a missed one is marked as a make-up`() {
        val s = setup()
        val missed = lesson(s, today.minusDays(14), "held", null, "absent_makeup", null)
        lesson(s, today.minusDays(7), "held", "Reposição feita", "present", null, makeupFor = missed)
        val body = get(OWNER, s.student).andExpect { status { isOk() } }.andReturn().response.contentAsString
        check(JsonPath.read<List<Boolean>>(body, "$.lessons[*].makeup") == listOf(true, false)) { "makeup flags were ${JsonPath.read<Any>(body, "$.lessons[*].makeup")}" }
    }

    @Test
    fun `another teacher and the owner of another school do not find the student`() {
        val s = setup()
        lesson(s, today.minusDays(7), "held", "Relatório", "present", null)
        get(OTHER_TEACHER, s.student).andExpect { status { isNotFound() } }
        get(OWNER_B, s.student).andExpect { status { isNotFound() } }
    }
}
