package br.com.escolamusica.api.profiles

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.shared.security.UserToken
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.get
import org.springframework.test.web.servlet.put
import java.util.UUID

class ProfileControllerTest : ApiTestBase() {

    private fun getProfile(user: UUID, role: String? = null) = mockMvc.get("/profile") {
        header("Authorization", "Bearer ${token(sub = user)}")
        if (role != null) header(UserToken.ROLE_HEADER, role)
    }

    @Test
    fun `the owner gets their own profile`() {
        getProfile(OWNER).andExpect {
            status { isOk() }
            jsonPath("$.id") { value(OWNER.toString()) }
            jsonPath("$.role") { value("owner") }
            jsonPath("$.roles.length()") { value(1) }
            jsonPath("$.roles[0]") { value("owner") }
            jsonPath("$.schoolId") { isNumber() }
            jsonPath("$.schoolName") { value("Educação Musical") }
        }
    }

    @Test
    fun `a teacher gets their own profile`() {
        getProfile(TEACHER).andExpect {
            status { isOk() }
            jsonPath("$.id") { value(TEACHER.toString()) }
            jsonPath("$.name") { value("Ana") }
            jsonPath("$.role") { value("teacher") }
            jsonPath("$.schoolName") { value("Educação Musical") }
        }
    }

    @Test
    fun `another teacher gets their own profile, not the first teacher's`() {
        getProfile(OTHER_TEACHER).andExpect {
            status { isOk() }
            jsonPath("$.id") { value(OTHER_TEACHER.toString()) }
            jsonPath("$.name") { value("Bia") }
            jsonPath("$.role") { value("teacher") }
        }
    }

    @Test
    fun `a login without a profile gets 404 with a message`() {
        getProfile(UUID.fromString("00000000-0000-0000-0000-0000000000ff")).andExpect {
            status { isNotFound() }
            jsonPath("$.message") { value("Seu login não tem um perfil no app.") }
        }
    }

    @Test
    fun `the old path still answers, for app versions that call it`() {
        mockMvc.get("/me") { header("Authorization", "Bearer ${token(sub = TEACHER)}") }.andExpect {
            status { isOk() }
            jsonPath("$.id") { value(TEACHER.toString()) }
        }
    }

    @Test
    fun `a login with two roles gets both, and no active role until it picks one`() {
        getProfile(OWNER_WHO_TEACHES).andExpect {
            status { isOk() }
            jsonPath("$.roles.length()") { value(2) }
            jsonPath("$.roles[0]") { value("owner") }
            jsonPath("$.roles[1]") { value("teacher") }
            jsonPath("$.role") { doesNotExist() }
            jsonPath("$.schoolName") { value("Educação Musical") }
        }
        getProfile(OWNER_WHO_TEACHES, "teacher").andExpect { jsonPath("$.role") { value("teacher") } }
    }

    @Test
    fun `a role the login does not hold is not active, so the app asks again`() {
        getProfile(TEACHER, "owner").andExpect {
            status { isOk() }
            jsonPath("$.role") { doesNotExist() }
            jsonPath("$.roles.length()") { value(1) }
            jsonPath("$.roles[0]") { value("teacher") }
        }
    }

    @Test
    fun `the administrator of another school gets their own school`() {
        getProfile(OWNER_B).andExpect {
            status { isOk() }
            jsonPath("$.role") { value("owner") }
            jsonPath("$.schoolName") { value("Escola B") }
        }
    }

    @Test
    fun `a login with no active role gets no role and no school`() {
        for (user in listOf(ENDED, NO_SCHOOL)) {
            getProfile(user).andExpect {
                status { isOk() }
                jsonPath("$.roles") { isEmpty() }
                jsonPath("$.role") { doesNotExist() }
                jsonPath("$.schoolId") { doesNotExist() }
            }
        }
    }

    @Test
    fun `an unknown role in the header gets 400`() {
        getProfile(OWNER, "admin").andExpect { status { isBadRequest() } }
    }

    private fun rename(user: UUID, json: String) = mockMvc.put("/profile/name") {
        header("Authorization", "Bearer ${token(sub = user)}")
        contentType = MediaType.APPLICATION_JSON
        content = json
    }

    @Test
    fun `a teacher renames themselves and nobody else`() {
        rename(OTHER_TEACHER, """{"name":"  Beatriz Souza  "}""").andExpect {
            status { isOk() }
            jsonPath("$.name") { value("Beatriz Souza") }
        }
        getProfile(OTHER_TEACHER).andExpect { jsonPath("$.name") { value("Beatriz Souza") } }
        getProfile(TEACHER).andExpect { jsonPath("$.name") { value("Ana") } }
        rename(OTHER_TEACHER, """{"name":"Bia"}""").andExpect { status { isOk() } }
    }

    @Test
    fun `a blank or long name is refused with the app's messages`() {
        rename(TEACHER, """{"name":"   "}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Informe seu nome.") }
        }
        rename(TEACHER, """{"name":"${"a".repeat(61)}"}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Use no máximo 60 letras no nome.") }
        }
        getProfile(TEACHER).andExpect { jsonPath("$.name") { value("Ana") } }
    }

    @Test
    fun `a login without a profile cannot rename and no token is a 401`() {
        rename(UUID.randomUUID(), """{"name":"Fulano"}""").andExpect { status { isNotFound() } }
        mockMvc.put("/profile/name") { contentType = MediaType.APPLICATION_JSON; content = """{"name":"X"}""" }.andExpect { status { isUnauthorized() } }
    }
}
