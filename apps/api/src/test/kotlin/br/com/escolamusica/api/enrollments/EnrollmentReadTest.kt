package br.com.escolamusica.api.enrollments

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.ScheduleTestData
import br.com.escolamusica.api.ScheduleTestData.unique
import org.junit.jupiter.api.Test
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.get
import java.util.UUID

class EnrollmentReadTest : ApiTestBase() {

    private fun list(user: UUID?, query: String = ""): ResultActionsDsl = mockMvc.get("/enrollments$query") {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    private fun teacherOf(user: UUID): Long =
        jdbc.sql("select id from teachers where profile_id = :user").param("user", user).query(Long::class.java).single()

    @Test
    fun `the owner reads enrollments with the fee and the weekly slots, and can filter by student`() {
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val plan = ScheduleTestData.plan(jdbc, unique("Plano"), 1)
        val slot = ScheduleTestData.slot(jdbc, teacher, room, 2, "17:00")
        val student = ScheduleTestData.student(jdbc, unique("Aluno"))
        val other = ScheduleTestData.student(jdbc, unique("Outro"))
        val enrollment = ScheduleTestData.enroll(jdbc, student, teacher, plan, slot)
        ScheduleTestData.enroll(jdbc, other, teacher, plan)
        list(OWNER, "?studentId=$student").andExpect {
            status { isOk() }
            jsonPath("$.enrollments.length()") { value(1) }
            jsonPath("$.enrollments[0].id") { value(enrollment) }
            jsonPath("$.enrollments[0].monthlyFee") { value(100.0) }
            jsonPath("$.enrollments[0].status") { value("active") }
            jsonPath("$.enrollments[0].classesPerWeek") { value(1) }
            jsonPath("$.enrollments[0].slots[0].weekday") { value(2) }
            jsonPath("$.enrollments[0].slots[0].startTime") { value("17:00:00") }
        }
        list(OWNER).andExpect {
            status { isOk() }
            jsonPath("$.enrollments[?(@.studentId == $other)]") { isNotEmpty() }
        }
    }

    @Test
    fun `a teacher reads only the active enrollments of their students, without the fee`() {
        val mine = teacherOf(TEACHER)
        val someoneElse = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val plan = ScheduleTestData.plan(jdbc, unique("Plano"), 1)
        val slot = ScheduleTestData.slot(jdbc, mine, room, 4, "09:00")
        val own = ScheduleTestData.student(jdbc, unique("Aluno"))
        val ended = ScheduleTestData.student(jdbc, unique("Antigo"))
        val notMine = ScheduleTestData.student(jdbc, unique("Alheio"))
        ScheduleTestData.enroll(jdbc, own, mine, plan, slot)
        ScheduleTestData.enroll(jdbc, ended, mine, plan, status = "ended")
        ScheduleTestData.enroll(jdbc, notMine, someoneElse, plan)
        val body = list(TEACHER).andExpect {
            status { isOk() }
            jsonPath("$.enrollments[?(@.studentId == $own)]") { isNotEmpty() }
            jsonPath("$.enrollments[?(@.studentId == $ended)]") { isEmpty() }
            jsonPath("$.enrollments[?(@.studentId == $notMine)]") { isEmpty() }
        }.andReturn().response.contentAsString
        check(!Regex("\"monthlyFee\":\\d").containsMatchIn(body))
    }

    @Test
    fun `another teacher and the owner of another school see nothing of it`() {
        val mine = teacherOf(TEACHER)
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val plan = ScheduleTestData.plan(jdbc, unique("Plano"), 1)
        val slot = ScheduleTestData.slot(jdbc, mine, room, 5, "10:00")
        val student = ScheduleTestData.student(jdbc, unique("Aluno"))
        ScheduleTestData.enroll(jdbc, student, mine, plan, slot)
        list(OTHER_TEACHER).andExpect { jsonPath("$.enrollments[?(@.studentId == $student)]") { isEmpty() } }
        list(OWNER_B).andExpect { jsonPath("$.enrollments[?(@.studentId == $student)]") { isEmpty() } }
        list(NO_SCHOOL).andExpect { status { isForbidden() } }
        list(null).andExpect { status { isUnauthorized() } }
    }
}
