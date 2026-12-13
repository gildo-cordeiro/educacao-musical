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
        create(NEW_LOGIN, """{"name": "  Escola Nova  ", "taxId": "11.222.333/0001-81"}""").andExpect {
            status { isCreated() }
            jsonPath("$.name") { value("Escola Nova") }
            jsonPath("$.taxId") { value("11222333000181") }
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
        create(OTHER_NEW_LOGIN, """{"name": "Escola Vazia", "taxId": "11444777000161"}""").andExpect { status { isCreated() } }
        mockMvc.get("/payouts?month=2026-12") { header("Authorization", "Bearer ${token(sub = OTHER_NEW_LOGIN)}") }.andExpect {
            status { isOk() }
            jsonPath("$.payouts") { isEmpty() }
        }
        check(jdbc.sql("select count(*) from rooms r join schools s on s.id = r.school_id where s.name = 'Escola Vazia'").query(Long::class.java).single() == 0L)
    }

    @Test
    fun `a login that already belongs to a school cannot create another`() {
        for (user in listOf(OWNER, TEACHER, OWNER_B, ENDED)) {
            create(user, """{"name": "Outra", "taxId": "11444777000161"}""").andExpect {
                status { isConflict() }
                jsonPath("$.message") { value("Seu login já pertence a uma escola.") }
            }
        }
    }

    @Test
    fun `a blank or missing name gets 400 with a message`() {
        create(NO_SCHOOL, """{"name": "   ", "taxId": "11444777000161"}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Informe o nome da escola.") }
        }
        create(NO_SCHOOL, """{"name": "Escola"}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Informe o CNPJ da escola.") }
        }
    }

    @Test
    fun `an invalid CNPJ gets 400`() {
        for (taxId in listOf("12345678000100", "11111111111111", "123")) {
            create(NO_SCHOOL, """{"name": "Escola", "taxId": "$taxId"}""").andExpect {
                status { isBadRequest() }
                jsonPath("$.message") { value("CNPJ inválido. Confira os 14 números.") }
            }
        }
    }

    @Test
    fun `a CNPJ already used by another school gets a message`() {
        create(THIRD_NEW_LOGIN, """{"name": "Primeira", "taxId": "27865757000102"}""").andExpect { status { isCreated() } }
        create(SAME_CNPJ_LOGIN, """{"name": "Segunda", "taxId": "27.865.757/0001-02"}""").andExpect {
            status { isUnprocessableEntity() }
            jsonPath("$.message") { value("Já existe uma escola com este CNPJ.") }
        }
    }

    @Test
    fun `without a token it gets 401`() {
        mockMvc.post("/schools") { contentType = MediaType.APPLICATION_JSON; content = """{"name": "X", "taxId": "11444777000161"}""" }
            .andExpect { status { isUnauthorized() } }
    }
}
