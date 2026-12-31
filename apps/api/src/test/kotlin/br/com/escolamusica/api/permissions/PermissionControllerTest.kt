package br.com.escolamusica.api.permissions

import br.com.escolamusica.api.ApiTestBase
import org.junit.jupiter.api.AfterEach
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.get
import org.springframework.test.web.servlet.put
import java.util.UUID

class PermissionControllerTest : ApiTestBase() {

    @AfterEach
    fun clean() {
        jdbc.sql("delete from teacher_permissions").update()
    }

    private fun list(user: UUID) = mockMvc.get("/permissions/teachers") {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    private fun set(user: UUID, key: String, body: String) = mockMvc.put("/permissions/teachers/$key") {
        header("Authorization", "Bearer ${token(sub = user)}")
        contentType = MediaType.APPLICATION_JSON
        content = body
    }

    private fun profile(user: UUID) = mockMvc.get("/profile") {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    @Test
    fun `the owner sees every permission with its default`() {
        list(OWNER).andExpect {
            status { isOk() }
            jsonPath("$.permissions.length()") { value(26) }
            jsonPath("$.permissions[?(@.key == 'own_payouts')].enabled") { value(true) }
            jsonPath("$.permissions[?(@.key == 'payouts_per_student')].enabled") { value(false) }
            jsonPath("$.permissions[?(@.key == 'students_manage')].available") { value(true) }
            jsonPath("$.permissions[?(@.key == 'enrollments_manage')].available") { value(false) }
        }
    }

    @Test
    fun `the owner turns a permission off and on again`() {
        set(OWNER, "own_payouts", """{"enabled":false}""").andExpect {
            status { isOk() }
            jsonPath("$.permissions[?(@.key == 'own_payouts')].enabled") { value(false) }
        }
        set(OWNER, "own_payouts", """{"enabled":true}""").andExpect {
            jsonPath("$.permissions[?(@.key == 'own_payouts')].enabled") { value(true) }
        }
        check(jdbc.sql("select count(*) from teacher_permissions").query(Long::class.java).single() == 1L)
    }

    @Test
    fun `a permission that is not available yet, or unknown, is refused`() {
        set(OWNER, "enrollments_manage", """{"enabled":true}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Essa permissão ainda não está disponível.") }
        }
        set(OWNER, "nothing", """{"enabled":true}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Permissão desconhecida.") }
        }
    }

    @Test
    fun `a teacher cannot read or change the permissions`() {
        for (teacher in listOf(TEACHER, OTHER_TEACHER)) {
            list(teacher).andExpect { status { isForbidden() } }
            set(teacher, "payouts_per_student", """{"enabled":true}""").andExpect { status { isForbidden() } }
        }
        check(jdbc.sql("select count(*) from teacher_permissions").query(Long::class.java).single() == 0L)
    }

    @Test
    fun `another school's owner does not change this school's permissions`() {
        set(OWNER_B, "own_payouts", """{"enabled":false}""").andExpect { status { isOk() } }
        profile(TEACHER).andExpect { jsonPath("$.permissions[?(@ == 'own_payouts')]") { isNotEmpty() } }
        list(OWNER).andExpect { jsonPath("$.permissions[?(@.key == 'own_payouts')].enabled") { value(true) } }
    }

    @Test
    fun `the profile lists what the caller may do`() {
        profile(TEACHER).andExpect {
            jsonPath("$.permissions[?(@ == 'own_payouts')]") { isNotEmpty() }
            jsonPath("$.permissions[?(@ == 'payouts_per_student')]") { isEmpty() }
            jsonPath("$.permissions[?(@ == 'students_manage')]") { isEmpty() }
        }
        set(OWNER, "payouts_per_student", """{"enabled":true}""").andExpect { status { isOk() } }
        set(OWNER, "own_payouts", """{"enabled":false}""").andExpect { status { isOk() } }
        profile(TEACHER).andExpect {
            jsonPath("$.permissions[?(@ == 'own_payouts')]") { isEmpty() }
            jsonPath("$.permissions[?(@ == 'payouts_per_student')]") { isNotEmpty() }
        }
        profile(OWNER).andExpect { jsonPath("$.permissions.length()") { value(26) } }
    }
}
