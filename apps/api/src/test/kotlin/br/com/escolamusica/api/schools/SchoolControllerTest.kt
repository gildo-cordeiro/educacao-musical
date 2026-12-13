package br.com.escolamusica.api.schools

import br.com.escolamusica.api.ApiTestBase
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.get
import org.springframework.test.web.servlet.post
import java.util.UUID

class SchoolControllerTest : ApiTestBase() {

    private fun create(user: UUID, body: String) = mockMvc.post("/schools") {
        header("Authorization", "Bearer ${token(sub = user)}")
        contentType = MediaType.APPLICATION_JSON
        content = body
    }

    @Test
    fun `a login without a school creates one and becomes its administrator`() {
        create(NEW_LOGIN, """{"name": "  Escola Nova  "}""").andExpect {
            status { isCreated() }
            jsonPath("$.name") { value("Escola Nova") }
            jsonPath("$.id") { isNumber() }
        }
        mockMvc.get("/profile") { header("Authorization", "Bearer ${token(sub = NEW_LOGIN)}") }.andExpect {
            status { isOk() }
            jsonPath("$.role") { value("owner") }
            jsonPath("$.schoolName") { value("Escola Nova") }
        }
    }

    @Test
    fun `the new school starts empty and does not see the other schools' data`() {
        create(OTHER_NEW_LOGIN, """{"name": "Escola Vazia"}""").andExpect { status { isCreated() } }
        mockMvc.get("/payouts?month=2026-12") { header("Authorization", "Bearer ${token(sub = OTHER_NEW_LOGIN)}") }.andExpect {
            status { isOk() }
            jsonPath("$.payouts") { isEmpty() }
        }
        check(jdbc.sql("select count(*) from rooms r join schools s on s.id = r.school_id where s.name = 'Escola Vazia'").query(Long::class.java).single() == 0L)
    }

    @Test
    fun `a login that already belongs to a school cannot create another`() {
        for (user in listOf(OWNER, TEACHER, OWNER_B, ENDED)) {
            create(user, """{"name": "Outra"}""").andExpect {
                status { isConflict() }
                jsonPath("$.message") { value("Seu login já pertence a uma escola.") }
            }
        }
    }

    @Test
    fun `a blank or missing name gets 400 with a message`() {
        for (body in listOf("""{"name": "   "}""", "{}")) {
            create(NO_SCHOOL, body).andExpect {
                status { isBadRequest() }
                jsonPath("$.message") { value("Informe o nome da escola.") }
            }
        }
    }

    @Test
    fun `without a token it gets 401`() {
        mockMvc.post("/schools") { contentType = MediaType.APPLICATION_JSON; content = """{"name": "X"}""" }
            .andExpect { status { isUnauthorized() } }
    }
}
