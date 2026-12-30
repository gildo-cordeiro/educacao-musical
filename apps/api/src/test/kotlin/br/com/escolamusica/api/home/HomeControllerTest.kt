package br.com.escolamusica.api.home

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.ScheduleTestData
import br.com.escolamusica.api.ScheduleTestData.unique
import com.jayway.jsonpath.JsonPath
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.get
import org.springframework.test.web.servlet.post
import java.time.LocalDate
import java.time.ZoneId
import java.util.UUID

class HomeControllerTest : ApiTestBase() {

    private fun home(user: UUID): String = mockMvc.get("/home") {
        header("Authorization", "Bearer ${token(sub = user)}")
    }.andExpect { status { isOk() } }.andReturn().response.contentAsString

    private fun trialToday(name: String, teacher: Long) {
        val today = LocalDate.now(ZoneId.of("America/Sao_Paulo"))
        val body = """{"name":"$name","teacherId":$teacher,"trialClassAt":"${today}T23:00:00-03:00"}"""
        mockMvc.post("/leads") {
            header("Authorization", "Bearer ${token(sub = OWNER)}")
            contentType = MediaType.APPLICATION_JSON
            content = body
        }.andExpect { status { isCreated() } }
    }

    @Test
    fun `the owner sees the money summary and the trial classes of today`() {
        val name = unique("Hoje")
        trialToday(name, ScheduleTestData.teacher(jdbc, unique("Prof")))
        val body = home(OWNER)
        check(JsonPath.read<Any?>(body, "$.money") != null) { "money missing for the owner" }
        check(JsonPath.read<Any?>(body, "$.money.overdue.count") != null) { "overdue missing" }
        val trials = JsonPath.read<List<String>>(body, "$.trials[?(@.name == '$name')].name")
        check(trials == listOf(name)) { "trial of today missing: $trials" }
    }

    @Test
    fun `a teacher sees no money and only their own trial classes`() {
        val mine = unique("Minha")
        val notMine = unique("Dele")
        trialToday(mine, ScheduleTestData.teacherOf(jdbc, TEACHER))
        trialToday(notMine, ScheduleTestData.teacher(jdbc, unique("Outro")))
        val body = home(TEACHER)
        check(JsonPath.read<Any?>(body, "$.money") == null) { "money leaked to a teacher" }
        check(JsonPath.read<List<Any>>(body, "$.attention").isEmpty()) { "attention leaked to a teacher" }
        val names = JsonPath.read<List<String>>(body, "$.trials[*].name")
        check(mine in names) { "own trial missing" }
        check(notMine !in names) { "another teacher's trial leaked" }
    }

    @Test
    fun `the owner sees an overdue invoice in the attention list and a teacher does not`() {
        val student = unique("Devedor")
        val studentId = ScheduleTestData.student(jdbc, student)
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val plan = ScheduleTestData.plan(jdbc, unique("Plano"), 1)
        val enrollment = ScheduleTestData.enroll(jdbc, studentId, teacher, plan)
        val today = LocalDate.now(ZoneId.of("America/Sao_Paulo"))
        jdbc.sql("delete from invoices where enrollment_id = :e").param("e", enrollment).update()
        jdbc.sql("insert into invoices (enrollment_id, reference_month, due_date, amount) values (:e, :m, :d, 321)")
            .param("e", enrollment).param("m", today.withDayOfMonth(1)).param("d", today.minusDays(4)).update()
        val body = home(OWNER)
        val late = JsonPath.read<List<Number>>(body, "$.attention[?(@.title == '$student')].daysLate")
        check(late.map { it.toInt() } == listOf(4)) { "overdue invoice missing or wrong: $late" }
        check(JsonPath.read<Number>(body, "$.money.overdue.count").toInt() >= 1) { "overdue total missing" }
        check(student !in JsonPath.read<List<String>>(home(TEACHER), "$.attention[*].title")) { "invoice leaked to a teacher" }
    }
}
