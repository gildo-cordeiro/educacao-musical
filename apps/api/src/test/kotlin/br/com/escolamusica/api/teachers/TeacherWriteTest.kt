package br.com.escolamusica.api.teachers

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.ScheduleTestData
import br.com.escolamusica.api.ScheduleTestData.unique
import com.jayway.jsonpath.JsonPath
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.delete
import org.springframework.test.web.servlet.post
import org.springframework.test.web.servlet.put
import java.util.UUID

class TeacherWriteTest : ApiTestBase() {

    private fun post(user: UUID, json: String): ResultActionsDsl = mockMvc.post("/teachers") {
        header("Authorization", "Bearer ${token(sub = user)}")
        contentType = MediaType.APPLICATION_JSON
        content = json
    }

    private fun put(user: UUID, id: Long, json: String): ResultActionsDsl = mockMvc.put("/teachers/$id") {
        header("Authorization", "Bearer ${token(sub = user)}")
        contentType = MediaType.APPLICATION_JSON
        content = json
    }

    private fun delete(user: UUID, id: Long): ResultActionsDsl = mockMvc.delete("/teachers/$id") {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    private fun count(sql: String, vararg params: Pair<String, Any>): Long =
        jdbc.sql(sql).params(params.toMap()).query(Long::class.java).single()

    private fun create(user: UUID, json: String): Long {
        val body = post(user, json).andExpect { status { isCreated() } }.andReturn().response.contentAsString
        return JsonPath.read<Number>(body, "$.id").toLong()
    }

    @Test
    fun `the owner creates a teacher with instruments, changes it and deletes it`() {
        val instrument = ScheduleTestData.instrument(jdbc)
        val name = unique("Prof")
        val id = create(OWNER, """{"name":"$name","phone":"85999990000","pixKey":"a@b.com","payoutPercentage":45.5,"instrumentIds":[$instrument]}""")
        check(count("select count(*) from teachers where id = :t and payout_percentage = 45.5 and active", "t" to id) == 1L)
        check(count("select count(*) from teacher_instruments where teacher_id = :t and instrument_id = :i", "t" to id, "i" to instrument) == 1L)
        put(OWNER, id, """{"name":"$name","phone":null,"pixKey":null,"payoutPercentage":50,"active":false,"instrumentIds":[]}""")
            .andExpect { status { isOk() } }
        check(count("select count(*) from teachers where id = :t and not active and phone is null", "t" to id) == 1L)
        check(count("select count(*) from teacher_instruments where teacher_id = :t", "t" to id) == 0L)
        delete(OWNER, id).andExpect { status { isNoContent() } }
        delete(OWNER, id).andExpect { status { isNotFound() } }
    }

    @Test
    fun `teachers cannot write, and an owner of another school finds nothing`() {
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        post(TEACHER, """{"name":"X"}""").andExpect { status { isForbidden() } }
        put(TEACHER, teacher, """{"name":"X"}""").andExpect { status { isForbidden() } }
        delete(TEACHER, teacher).andExpect { status { isForbidden() } }
        put(OTHER_TEACHER, teacher, """{"name":"X"}""").andExpect { status { isForbidden() } }
        delete(OTHER_TEACHER, teacher).andExpect { status { isForbidden() } }
        put(OWNER_B, teacher, """{"name":"X"}""").andExpect { status { isNotFound() } }
        delete(OWNER_B, teacher).andExpect { status { isNotFound() } }
        check(count("select count(*) from teachers where id = :t and name <> 'X'", "t" to teacher) == 1L)
    }

    @Test
    fun `instruments of another school are refused`() {
        val foreign = ScheduleTestData.instrument(jdbc, ScheduleTestData.SCHOOL_B)
        post(OWNER, """{"name":"${unique("Prof")}","instrumentIds":[$foreign]}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Escolha só instrumentos cadastrados na escola.") }
        }
    }

    @Test
    fun `incomplete data gets a Portuguese message`() {
        post(OWNER, """{"name":""}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Informe o nome do professor.") }
        }
        post(OWNER, """{"name":"Ana","payoutPercentage":120}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("O percentual do repasse vai de 0 a 100.") }
        }
    }
}
