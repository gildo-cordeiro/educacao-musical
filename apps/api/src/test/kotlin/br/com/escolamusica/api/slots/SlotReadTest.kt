package br.com.escolamusica.api.slots

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.ScheduleTestData
import br.com.escolamusica.api.ScheduleTestData.unique
import org.junit.jupiter.api.Test
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.get
import java.util.UUID

class SlotReadTest : ApiTestBase() {

    private fun list(user: UUID?): ResultActionsDsl = mockMvc.get("/slots") {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    private fun teacherOf(user: UUID): Long =
        jdbc.sql("select id from teachers where profile_id = :user").param("user", user).query(Long::class.java).single()

    @Test
    fun `the owner reads every slot of the school with the students booked in it`() {
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val plan = ScheduleTestData.plan(jdbc, unique("Plano"), 1)
        val slot = ScheduleTestData.slot(jdbc, teacher, room, 3, "15:00", capacity = 2)
        val student = ScheduleTestData.student(jdbc, unique("Aluno"))
        val ended = ScheduleTestData.student(jdbc, unique("Antigo"))
        ScheduleTestData.enroll(jdbc, student, teacher, plan, slot)
        ScheduleTestData.enroll(jdbc, ended, teacher, plan, slot, status = "ended")
        list(OWNER).andExpect {
            status { isOk() }
            jsonPath("$.slots[?(@.id == $slot)].capacity") { value(listOf(2)) }
            jsonPath("$.slots[?(@.id == $slot)].startTime") { value(listOf("15:00:00")) }
            jsonPath("$.slots[?(@.id == $slot)].students[0].studentId") { value(listOf(student.toInt())) }
            jsonPath("$.slots[?(@.id == $slot)].students.length()") { value(listOf(1)) }
        }
    }

    @Test
    fun `a teacher reads only their own slots, and another school's owner sees none of them`() {
        val mine = teacherOf(TEACHER)
        val other = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val ownSlot = ScheduleTestData.slot(jdbc, mine, room, 1, "08:00")
        val otherSlot = ScheduleTestData.slot(jdbc, other, room, 1, "09:00")
        list(TEACHER).andExpect {
            status { isOk() }
            jsonPath("$.slots[?(@.id == $ownSlot)]") { isNotEmpty() }
            jsonPath("$.slots[?(@.id == $otherSlot)]") { isEmpty() }
        }
        list(OTHER_TEACHER).andExpect { jsonPath("$.slots[?(@.id == $ownSlot)]") { isEmpty() } }
        list(OWNER_B).andExpect { jsonPath("$.slots[?(@.id == $ownSlot)]") { isEmpty() } }
        list(NO_SCHOOL).andExpect { status { isForbidden() } }
        list(null).andExpect { status { isUnauthorized() } }
    }
}
