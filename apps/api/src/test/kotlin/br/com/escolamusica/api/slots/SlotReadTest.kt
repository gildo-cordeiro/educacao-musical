package br.com.escolamusica.api.slots

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.ScheduleTestData
import br.com.escolamusica.api.ScheduleTestData.unique
import com.jayway.jsonpath.JsonPath
import org.junit.jupiter.api.Test
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.get
import java.util.UUID

class SlotReadTest : ApiTestBase() {

    private fun list(user: UUID?): ResultActionsDsl = mockMvc.get("/slots") {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    @Test
    fun `the owner reads every slot of the school with the students booked in it`() {
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val plan = ScheduleTestData.plan(jdbc, unique("Plano"), 1)
        val slot = ScheduleTestData.slot(jdbc, teacher, room, 3, "15:00", kind = "group", capacity = 2)
        val student = ScheduleTestData.student(jdbc, unique("Aluno"))
        val ended = ScheduleTestData.student(jdbc, unique("Antigo"))
        ScheduleTestData.enroll(jdbc, student, teacher, plan, slot)
        ScheduleTestData.enroll(jdbc, ended, teacher, plan, slot, status = "ended")
        val body = list(OWNER).andExpect { status { isOk() } }.andReturn().response.contentAsString
        val found = JsonPath.read<List<Map<String, Any>>>(body, "$.slots[?(@.id == $slot)]")
        check(found.size == 1) { "expected one slot, got $found" }
        val row = found.single()
        check(row["capacity"] == 2) { "capacity in $row" }
        check(row["startTime"] == "15:00:00") { "startTime in $row" }
        val students = row["students"] as List<*>
        check(students.size == 1) { "students in $row" }
        val booked = students.single() as Map<*, *>
        check(booked["studentId"] == student.toInt()) { "student in $row" }
        check(!(booked["studentName"] as String?).isNullOrBlank()) { "student name in $row" }
        check(!(booked["instrumentName"] as String?).isNullOrBlank()) { "instrument of the student in $row" }
    }

    @Test
    fun `a teacher reads only their own slots, and another school's owner sees none of them`() {
        val mine = ScheduleTestData.teacherOf(jdbc, TEACHER)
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

    @Test
    fun `a teacher reads the students and instruments booked in their own slot`() {
        val mine = ScheduleTestData.teacherOf(jdbc, TEACHER)
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val plan = ScheduleTestData.plan(jdbc, unique("Plano"), 1)
        val slot = ScheduleTestData.slot(jdbc, mine, room, 5, "17:25")
        val student = ScheduleTestData.student(jdbc, unique("Aluno"))
        ScheduleTestData.enroll(jdbc, student, mine, plan, slot)
        val body = list(TEACHER).andExpect { status { isOk() } }.andReturn().response.contentAsString
        val found = JsonPath.read<List<Map<String, Any>>>(body, "$.slots[?(@.id == $slot)]")
        check(found.size == 1) { "expected one slot, got $found" }
        val booked = found.single()["students"] as List<*>
        check(booked.size == 1) { "students in ${found.single()}" }
        val row = booked.single() as Map<*, *>
        check(!(row["studentName"] as String?).isNullOrBlank()) { "student name in $row" }
        check(!(row["instrumentName"] as String?).isNullOrBlank()) { "instrument in $row" }
    }
}
