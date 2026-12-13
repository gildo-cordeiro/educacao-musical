package br.com.escolamusica.api.schools

import br.com.escolamusica.api.ApiTestBase
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.get
import org.springframework.test.web.servlet.post
import org.springframework.test.web.servlet.put
import java.util.UUID

class SchoolControllerTest : ApiTestBase() {

    private fun create(user: UUID, body: String) = mockMvc.post("/schools") {
        header("Authorization", "Bearer ${token(sub = user)}")
        contentType = MediaType.APPLICATION_JSON
        content = body
    }

    @Test
    fun `a login without a school creates one and becomes its administrator`() {
        create(NEW_LOGIN, """{"name": "  Escola Nova  ", "cnpj": "11.222.333/0001-81"}""").andExpect {
            status { isCreated() }
            jsonPath("$.name") { value("Escola Nova") }
            jsonPath("$.cnpj") { value("11222333000181") }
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
        create(OTHER_NEW_LOGIN, """{"name": "Escola Vazia", "cnpj": "11444777000161"}""").andExpect { status { isCreated() } }
        mockMvc.get("/payouts?month=2026-12") { header("Authorization", "Bearer ${token(sub = OTHER_NEW_LOGIN)}") }.andExpect {
            status { isOk() }
            jsonPath("$.payouts") { isEmpty() }
        }
        check(jdbc.sql("select count(*) from rooms r join schools s on s.id = r.school_id where s.name = 'Escola Vazia'").query(Long::class.java).single() == 0L)
    }

    @Test
    fun `a login that already belongs to a school cannot create another`() {
        for (user in listOf(OWNER, TEACHER, OWNER_B, ENDED)) {
            create(user, """{"name": "Outra", "cnpj": "11444777000161"}""").andExpect {
                status { isConflict() }
                jsonPath("$.message") { value("Seu login já pertence a uma escola.") }
            }
        }
    }

    @Test
    fun `a blank or missing name gets 400 with a message`() {
        create(NO_SCHOOL, """{"name": "   ", "cnpj": "11444777000161"}""").andExpect {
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
        for (cnpj in listOf("12345678000100", "11111111111111", "123")) {
            create(NO_SCHOOL, """{"name": "Escola", "cnpj": "$cnpj"}""").andExpect {
                status { isBadRequest() }
                jsonPath("$.message") { value("CNPJ inválido. Confira os 14 números.") }
            }
        }
    }

    @Test
    fun `a CNPJ already used by another school gets a message`() {
        create(THIRD_NEW_LOGIN, """{"name": "Primeira", "cnpj": "27865757000102"}""").andExpect { status { isCreated() } }
        create(SAME_CNPJ_LOGIN, """{"name": "Segunda", "cnpj": "27.865.757/0001-02"}""").andExpect {
            status { isConflict() }
            jsonPath("$.message") { value("Já existe uma escola com este CNPJ.") }
        }
    }

    @Test
    fun `without a token it gets 401`() {
        mockMvc.post("/schools") { contentType = MediaType.APPLICATION_JSON; content = """{"name": "X", "cnpj": "11444777000161"}""" }
            .andExpect { status { isUnauthorized() } }
    }

    private fun update(user: UUID, body: String) = mockMvc.put("/school") {
        header("Authorization", "Bearer ${token(sub = user)}")
        contentType = MediaType.APPLICATION_JSON
        content = body
    }

    private fun settings(user: UUID) = mockMvc.get("/school") { header("Authorization", "Bearer ${token(sub = user)}") }

    @Test
    fun `the administrator edits only their own school's settings`() {
        update(
            OWNER_B,
            """{"name": "  Escola B ", "cnpj": "45.723.174/0001-10", "city": " Recife ", "phone": "81999990000",
                "pixKey": "escola@b.com", "defaultPayoutPercentage": 40.5}""",
        ).andExpect {
            status { isOk() }
            jsonPath("$.name") { value("Escola B") }
            jsonPath("$.cnpj") { value("45723174000110") }
            jsonPath("$.city") { value("Recife") }
        }
        settings(OWNER_B).andExpect {
            status { isOk() }
            jsonPath("$.pixKey") { value("escola@b.com") }
            jsonPath("$.defaultPayoutPercentage") { value(40.5) }
        }
        settings(OWNER).andExpect {
            status { isOk() }
            jsonPath("$.name") { value("Educação Musical") }
            jsonPath("$.pixKey") { doesNotExist() }
        }
    }

    @Test
    fun `a teacher cannot read or edit the school settings`() {
        settings(TEACHER).andExpect { status { isForbidden() } }
        update(TEACHER, """{"name": "X", "cnpj": "11444777000161", "defaultPayoutPercentage": 50}""")
            .andExpect { status { isForbidden() } }
        update(OTHER_TEACHER, """{"name": "X", "cnpj": "11444777000161", "defaultPayoutPercentage": 50}""")
            .andExpect { status { isForbidden() } }
    }

    @Test
    fun `invalid settings get 400 with a message`() {
        update(OWNER, """{"name": "Escola", "cnpj": "123", "defaultPayoutPercentage": 50}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("CNPJ inválido. Confira os 14 números.") }
        }
        update(OWNER, """{"name": "Escola", "cnpj": "11444777000161", "defaultPayoutPercentage": 101}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("O repasse padrão deve ficar entre 0 e 100.") }
        }
        update(OWNER, """{"name": "Escola", "cnpj": "11444777000161"}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Informe o percentual de repasse padrão.") }
        }
        update(OWNER, """{"name": "Escola", "cnpj": "11444777000161", "phone": "abc", "defaultPayoutPercentage": 50}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Informe o telefone com DDD, só números.") }
        }
    }

    @Test
    fun `a CNPJ used by another school cannot be saved`() {
        create(FOURTH_NEW_LOGIN, """{"name": "Outra Escola", "cnpj": "34028316000103"}""").andExpect { status { isCreated() } }
        update(OWNER, """{"name": "Educação Musical", "cnpj": "34028316000103", "defaultPayoutPercentage": 50}""").andExpect {
            status { isConflict() }
            jsonPath("$.message") { value("Já existe uma escola com este CNPJ.") }
        }
    }

    @Test
    fun `the administrator of a school without CNPJ can fill it in`() {
        update(OWNER, """{"name": "Educação Musical", "cnpj": "12.345.678/0001-95", "defaultPayoutPercentage": 50}""")
            .andExpect { status { isOk() } }
        settings(OWNER).andExpect { jsonPath("$.cnpj") { value("12345678000195") } }
    }

    @Test
    fun `the accent color is saved by the administrator and seen in the profile of everyone in that school only`() {
        update(OWNER_B, """{"name": "Escola B", "cnpj": "45723174000110", "defaultPayoutPercentage": 50, "accentColor": " #1e88e5 "}""").andExpect {
            status { isOk() }
            jsonPath("$.accentColor") { value("#1E88E5") }
        }
        settings(OWNER_B).andExpect { jsonPath("$.accentColor") { value("#1E88E5") } }
        mockMvc.get("/profile") { header("Authorization", "Bearer ${token(sub = OWNER_B)}") }
            .andExpect { jsonPath("$.accentColor") { value("#1E88E5") } }
        for (user in listOf(OWNER, TEACHER, OTHER_TEACHER)) {
            mockMvc.get("/profile") { header("Authorization", "Bearer ${token(sub = user)}") }
                .andExpect { jsonPath("$.accentColor") { doesNotExist() } }
        }
        update(OWNER_B, """{"name": "Escola B", "cnpj": "45723174000110", "defaultPayoutPercentage": 50}""").andExpect {
            status { isOk() }
            jsonPath("$.accentColor") { doesNotExist() }
        }
    }

    @Test
    fun `an accent color that is not #RRGGBB gets 400 and a teacher cannot set it`() {
        for (color in listOf("red", "#12345", "#GGGGGG", "123456")) {
            update(OWNER, """{"name": "Escola", "cnpj": "11444777000161", "defaultPayoutPercentage": 50, "accentColor": "$color"}""").andExpect {
                status { isBadRequest() }
                jsonPath("$.message") { value("Informe a cor no formato #RRGGBB.") }
            }
        }
        update(TEACHER, """{"name": "X", "cnpj": "11444777000161", "defaultPayoutPercentage": 50, "accentColor": "#1E88E5"}""")
            .andExpect { status { isForbidden() } }
    }
}
