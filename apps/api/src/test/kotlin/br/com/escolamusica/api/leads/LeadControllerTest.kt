package br.com.escolamusica.api.leads

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.ScheduleTestData
import br.com.escolamusica.api.ScheduleTestData.unique
import com.jayway.jsonpath.JsonPath
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.delete
import org.springframework.test.web.servlet.get
import org.springframework.test.web.servlet.post
import org.springframework.test.web.servlet.put
import java.util.UUID

class LeadControllerTest : ApiTestBase() {

    private fun list(user: UUID): String = mockMvc.get("/leads") {
        header("Authorization", "Bearer ${token(sub = user)}")
    }.andExpect { status { isOk() } }.andReturn().response.contentAsString

    private fun send(method: String, user: UUID, path: String, json: String): ResultActionsDsl {
        val auth = "Bearer ${token(sub = user)}"
        return if (method == "post") {
            mockMvc.post(path) { header("Authorization", auth); contentType = MediaType.APPLICATION_JSON; content = json }
        } else {
            mockMvc.put(path) { header("Authorization", auth); contentType = MediaType.APPLICATION_JSON; content = json }
        }
    }

    private fun create(user: UUID, name: String, teacher: Long? = null, instrument: Long? = null): Long {
        val body = """{"name":"$name","phone":"(85) 90000-0000","instrumentId":${instrument ?: "null"},"teacherId":${teacher ?: "null"},"trialClassAt":"2027-01-06T15:00:00-03:00"}"""
        val response = send("post", user, "/leads", body).andExpect { status { isCreated() } }.andReturn().response.contentAsString
        return JsonPath.read<Number>(response, "$.id").toLong()
    }

    private fun statusOf(id: Long): String =
        jdbc.sql("select status::text from leads where id = :i").param("i", id).query(String::class.java).single()

    @Test
    fun `the owner registers and changes a lead and sees it listed`() {
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val instrument = ScheduleTestData.instrument(jdbc)
        val name = unique("Interessado")
        val id = create(OWNER, name, teacher, instrument)
        val body = list(OWNER)
        val names = JsonPath.read<List<String>>(body, "$.leads[?(@.id == $id)].name")
        check(names == listOf(name)) { "lead not listed: $names" }
        val renamed = unique("Renomeado")
        send("put", OWNER, "/leads/$id", """{"name":"$renamed","trialClassAt":"2027-01-07T16:30:00-03:00","status":"attended"}""")
            .andExpect { status { isOk() } }
        check(statusOf(id) == "attended")
        check(jdbc.sql("select name from leads where id = :i").param("i", id).query(String::class.java).single() == renamed)
    }

    @Test
    fun `a lead needs a name and a trial class`() {
        send("post", OWNER, "/leads", """{"name":" ","trialClassAt":"2027-01-06T15:00:00-03:00"}""").andExpect { status { isBadRequest() } }
        send("post", OWNER, "/leads", """{"name":"${unique("X")}"}""").andExpect { status { isBadRequest() } }
        send("post", OWNER, "/leads", """{"name":"${unique("X")}","trialClassAt":"2027-01-06T15:00:00-03:00","instrumentId":99999999}""")
            .andExpect { status { isBadRequest() } }
    }

    @Test
    fun `a teacher sees only their own leads and can record the result`() {
        val mine = ScheduleTestData.teacherOf(jdbc, TEACHER)
        val other = ScheduleTestData.teacher(jdbc, unique("Outro"))
        val own = create(OWNER, unique("Meu"), mine)
        val notMine = create(OWNER, unique("Dele"), other)
        val ids = JsonPath.read<List<Number>>(list(TEACHER), "$.leads[*].id").map { it.toLong() }
        check(own in ids) { "own lead missing" }
        check(notMine !in ids) { "another teacher's lead leaked" }
        send("put", TEACHER, "/leads/$own/status", """{"status":"attended"}""").andExpect { status { isOk() } }
        check(statusOf(own) == "attended")
        send("put", TEACHER, "/leads/$notMine/status", """{"status":"attended"}""").andExpect { status { isNotFound() } }
        send("put", TEACHER, "/leads/$own/status", """{"status":"enrolled"}""").andExpect { status { isBadRequest() } }
    }

    @Test
    fun `a teacher cannot register or change a lead`() {
        val own = create(OWNER, unique("Meu"), ScheduleTestData.teacherOf(jdbc, TEACHER))
        send("post", TEACHER, "/leads", """{"name":"${unique("X")}","trialClassAt":"2027-01-06T15:00:00-03:00"}""").andExpect { status { isForbidden() } }
        send("put", TEACHER, "/leads/$own", """{"name":"Outro nome","trialClassAt":"2027-01-06T15:00:00-03:00"}""").andExpect { status { isForbidden() } }
        send("put", TEACHER, "/leads/$own/student", """{"studentId":1}""").andExpect { status { isForbidden() } }
    }

    @Test
    fun `the owner enrolls a lead as a student and its result is then locked`() {
        val id = create(OWNER, unique("Interessado"))
        val student = ScheduleTestData.student(jdbc, unique("Aluno"))
        send("put", OWNER, "/leads/$id/student", """{"studentId":99999999}""").andExpect { status { isBadRequest() } }
        send("put", OWNER, "/leads/$id/student", """{"studentId":$student}""").andExpect { status { isOk() } }
        check(statusOf(id) == "enrolled")
        check(jdbc.sql("select student_id from leads where id = :i").param("i", id).query(Long::class.java).single() == student)
        send("put", OWNER, "/leads/$id/student", """{"studentId":$student}""").andExpect { status { isUnprocessableEntity() } }
        send("put", OWNER, "/leads/$id/status", """{"status":"dropped"}""").andExpect { status { isUnprocessableEntity() } }
        send("put", OWNER, "/leads/$id", """{"name":"Mesmo","trialClassAt":"2027-01-06T15:00:00-03:00","status":"dropped"}""").andExpect { status { isOk() } }
        check(statusOf(id) == "enrolled")
    }

    @Test
    fun `another school cannot see or change a lead`() {
        val id = create(OWNER, unique("Interessado"))
        check(id !in JsonPath.read<List<Number>>(list(OWNER_B), "$.leads[*].id").map { it.toLong() })
        send("put", OWNER_B, "/leads/$id", """{"name":"X","trialClassAt":"2027-01-06T15:00:00-03:00"}""").andExpect { status { isNotFound() } }
        send("put", OWNER_B, "/leads/$id/status", """{"status":"dropped"}""").andExpect { status { isNotFound() } }
    }

    private fun remove(user: UUID, id: Long): ResultActionsDsl = mockMvc.delete("/leads/$id") {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    @Test
    fun `the owner deletes a lead, teachers get 403 and another school gets 404`() {
        val id = create(OWNER, unique("Interessado Excluir"))
        remove(TEACHER, id).andExpect { status { isForbidden() } }
        remove(OWNER_B, id).andExpect { status { isNotFound() } }
        check(jdbc.sql("select count(*) from leads where id = :i").param("i", id).query(Long::class.java).single() == 1L)
        remove(OWNER, id).andExpect { status { isNoContent() } }
        check(jdbc.sql("select count(*) from leads where id = :i").param("i", id).query(Long::class.java).single() == 0L)
        remove(OWNER, id).andExpect { status { isNotFound() } }
    }
}
