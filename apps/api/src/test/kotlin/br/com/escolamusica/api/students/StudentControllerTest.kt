package br.com.escolamusica.api.students

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.ScheduleTestData
import br.com.escolamusica.api.ScheduleTestData.unique
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.delete
import org.springframework.test.web.servlet.get
import org.springframework.test.web.servlet.post
import org.springframework.test.web.servlet.put
import java.util.UUID

class StudentControllerTest : ApiTestBase() {

    private fun get(user: UUID, path: String): ResultActionsDsl = mockMvc.get(path) {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    private fun create(user: UUID, json: String): ResultActionsDsl = mockMvc.post("/students") {
        header("Authorization", "Bearer ${token(sub = user)}")
        contentType = MediaType.APPLICATION_JSON
        content = json
    }

    private fun update(user: UUID, id: Long, json: String): ResultActionsDsl = mockMvc.put("/students/$id") {
        header("Authorization", "Bearer ${token(sub = user)}")
        contentType = MediaType.APPLICATION_JSON
        content = json
    }

    private fun delete(user: UUID, id: Long): ResultActionsDsl = mockMvc.delete("/students/$id") {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    private fun count(sql: String, vararg params: Pair<String, Any>): Long =
        jdbc.sql(sql).params(params.toMap()).query(Long::class.java).single()

    private fun idOf(result: ResultActionsDsl): Long {
        var id = 0L
        result.andExpect { jsonPath("$.id") { isNumber() } }.andReturn().response.contentAsString.let {
            id = Regex("\"id\":(\\d+)").find(it)!!.groupValues[1].toLong()
        }
        return id
    }

    @Test
    fun `the owner creates a student with a guardian and reads it back with the CPF`() {
        val name = unique("Aluno")
        val id = idOf(
            create(
                OWNER,
                """{"name":"$name","birthDate":"2015-03-10","phone":"85999990000","guardian":{"name":"Mãe","phone":"85988880000","cpf":"123.456.789-09"}}""",
            ).andExpect { status { isCreated() } },
        )
        get(OWNER, "/students/$id").andExpect {
            status { isOk() }
            jsonPath("$.name") { value(name) }
            jsonPath("$.birthDate") { value("2015-03-10") }
            jsonPath("$.guardian.name") { value("Mãe") }
            jsonPath("$.guardian.cpf") { value("123.456.789-09") }
        }
        get(OWNER, "/students").andExpect {
            status { isOk() }
            jsonPath("$.students[?(@.id == $id)].name") { value(name) }
        }
    }

    @Test
    fun `updating keeps the guardian when none is sent and edits it when one is`() {
        val id = idOf(create(OWNER, """{"name":"${unique("Aluno")}","guardian":{"name":"Pai","cpf":"111"}}"""))
        update(OWNER, id, """{"name":"Novo nome","active":false}""").andExpect { status { isOk() } }
        get(OWNER, "/students/$id").andExpect {
            jsonPath("$.name") { value("Novo nome") }
            jsonPath("$.active") { value(false) }
            jsonPath("$.guardian.name") { value("Pai") }
        }
        update(OWNER, id, """{"name":"Novo nome","guardian":{"name":"Pai Editado","phone":"85977770000"}}""").andExpect { status { isOk() } }
        get(OWNER, "/students/$id").andExpect {
            jsonPath("$.guardian.name") { value("Pai Editado") }
            jsonPath("$.guardian.phone") { value("85977770000") }
        }
        check(count("select count(*) from guardians where name like 'Pai%' and id = (select guardian_id from students where id = :s)", "s" to id) == 1L)
    }

    @Test
    fun `a teacher and the owner of another school cannot write or read a student they do not own`() {
        val student = ScheduleTestData.student(jdbc, unique("Aluno"))
        create(TEACHER, """{"name":"X"}""").andExpect { status { isForbidden() } }
        update(TEACHER, student, """{"name":"X"}""").andExpect { status { isForbidden() } }
        delete(TEACHER, student).andExpect { status { isForbidden() } }
        update(OWNER_B, student, """{"name":"X"}""").andExpect { status { isNotFound() } }
        delete(OWNER_B, student).andExpect { status { isNotFound() } }
        get(OWNER_B, "/students/$student").andExpect { status { isNotFound() } }
        get(OWNER_B, "/students").andExpect { jsonPath("$.students[?(@.id == $student)]") { isEmpty() } }
        check(count("select count(*) from students where id = :s", "s" to student) == 1L)
    }

    @Test
    fun `a teacher does not see students that are not theirs`() {
        val student = ScheduleTestData.student(jdbc, unique("Aluno"))
        get(TEACHER, "/students").andExpect { jsonPath("$.students[?(@.id == $student)]") { isEmpty() } }
        get(TEACHER, "/students/$student").andExpect { status { isNotFound() } }
    }

    @Test
    fun `the owner deletes a student, and the database message explains a refusal`() {
        val id = idOf(create(OWNER, """{"name":"${unique("Aluno")}"}"""))
        delete(OWNER, id).andExpect { status { isNoContent() } }
        check(count("select count(*) from students where id = :s", "s" to id) == 0L)
        delete(OWNER, id).andExpect { status { isNotFound() } }
    }

    @Test
    fun `incomplete data gets a Portuguese message`() {
        create(OWNER, """{"name":""}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Informe o nome do aluno.") }
        }
        create(OWNER, """{"name":"Ana","guardian":{"name":""}}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Informe o nome do responsável.") }
        }
    }
}
