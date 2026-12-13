package br.com.escolamusica.api.profiles

import br.com.escolamusica.api.ApiTestBase
import org.junit.jupiter.api.Test
import org.springframework.test.web.servlet.get
import java.util.UUID

class ProfileControllerTest : ApiTestBase() {

    private fun getProfile(user: UUID) = mockMvc.get("/profile") { header("Authorization", "Bearer ${token(sub = user)}") }

    @Test
    fun `the owner gets their own profile`() {
        getProfile(OWNER).andExpect {
            status { isOk() }
            jsonPath("$.id") { value(OWNER.toString()) }
            jsonPath("$.role") { value("owner") }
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
}
