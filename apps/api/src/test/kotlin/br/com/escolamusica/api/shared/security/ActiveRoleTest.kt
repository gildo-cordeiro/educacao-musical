package br.com.escolamusica.api.shared.security

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.web.NotFoundException
import org.junit.jupiter.api.Test
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.get
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PathVariable
import org.springframework.web.bind.annotation.RestController
import java.util.UUID

data class CallerAnswer(val role: String, val schoolId: Long, val visibleProfiles: Long)

@RestController
class ActiveRoleExamplesController(private val db: UserDatabase) {

    @GetMapping("/test/caller")
    fun caller(token: UserToken) = db.asUser(token) { sql ->
        val visible = sql.sql("select count(*) from profiles").query(Long::class.java).single()
        CallerAnswer(sql.caller.role.value, sql.caller.schoolId, visible)
    }

    @GetMapping("/test/owner-only")
    fun ownerOnly(token: UserToken) = db.asUser(token) { sql -> sql.caller.requireOwner() }

    @GetMapping("/test/rooms/{id}")
    fun room(token: UserToken, @PathVariable id: Long): String = db.asUser(token) { sql ->
        sql.sql("select name from rooms where id = :id and school_id = :school")
            .param("id", id)
            .param("school", sql.caller.schoolId)
            .query(String::class.java)
            .optional()
            .orElseThrow { NotFoundException("Sala não encontrada.") }
    }
}

class ActiveRoleTest : ApiTestBase() {

    private fun call(path: String, user: UUID, role: String? = null) = mockMvc.get(path) {
        header("Authorization", "Bearer ${token(sub = user)}")
        if (role != null) header(UserToken.ROLE_HEADER, role)
    }

    private fun ResultActionsDsl.refused(status: Int, message: String) = andExpect {
        status { isEqualTo(status) }
        jsonPath("$.message") { value(message) }
    }

    private fun roomOf(school: String): Long =
        jdbc.sql("select min(r.id) from rooms r join schools s on s.id = r.school_id where s.name = :school")
            .param("school", school)
            .query(Long::class.java)
            .single()

    @Test
    fun `a login with one role needs no header`() {
        call("/test/caller", OWNER).andExpect {
            status { isOk() }
            jsonPath("$.role") { value("owner") }
        }
        call("/test/caller", TEACHER).andExpect {
            status { isOk() }
            jsonPath("$.role") { value("teacher") }
            jsonPath("$.visibleProfiles") { value(1) }
        }
    }

    @Test
    fun `a login with one role may also send it`() {
        call("/test/caller", TEACHER, "teacher").andExpect { status { isOk() } }
    }

    @Test
    fun `a login with two roles and no header gets 400`() {
        call("/test/caller", OWNER_WHO_TEACHES).refused(400, Caller.CHOOSE_ROLE)
    }

    @Test
    fun `an administrator who teaches, with the teacher role, is a teacher only`() {
        call("/test/caller", OWNER_WHO_TEACHES, "teacher").andExpect {
            status { isOk() }
            jsonPath("$.role") { value("teacher") }
            jsonPath("$.visibleProfiles") { value(1) }
        }
        call("/test/owner-only", OWNER_WHO_TEACHES, "teacher").andExpect { status { isForbidden() } }
    }

    @Test
    fun `an administrator who teaches, with the administrator role, is an administrator`() {
        call("/test/caller", OWNER_WHO_TEACHES, "owner").andExpect {
            status { isOk() }
            jsonPath("$.role") { value("owner") }
        }
        call("/test/owner-only", OWNER_WHO_TEACHES, "owner").andExpect { status { isOk() } }
    }

    @Test
    fun `the role comes from user_roles, not from profiles`() {
        val profileRole = jdbc.sql("select role::text from profiles where id = :id")
            .param("id", OWNER_WHO_TEACHES).query(String::class.java).single()
        kotlin.test.assertEquals("teacher", profileRole)
        call("/test/owner-only", OWNER_WHO_TEACHES, "owner").andExpect { status { isOk() } }
    }

    @Test
    fun `a teacher who sends the administrator role gets 403`() {
        call("/test/caller", TEACHER, "owner").refused(403, Caller.ROLE_NOT_HELD)
    }

    @Test
    fun `a login whose roles all ended gets 403`() {
        call("/test/caller", ENDED).refused(403, Caller.NO_ROLE)
        call("/test/caller", ENDED, "teacher").refused(403, Caller.NO_ROLE)
    }

    @Test
    fun `an ended role gets 403`() {
        jdbc.sql("update user_roles set left_at = now() where user_id = :id and role = 'teacher'")
            .param("id", OTHER_TEACHER).update()
        jdbc.sql("insert into user_roles (school_id, user_id, role) select school_id, user_id, 'owner' from user_roles where user_id = :id")
            .param("id", OTHER_TEACHER).update()
        try {
            call("/test/caller", OTHER_TEACHER, "teacher").refused(403, Caller.ROLE_NOT_HELD)
            call("/test/caller", OTHER_TEACHER).andExpect { jsonPath("$.role") { value("owner") } }
        } finally {
            jdbc.sql("delete from user_roles where user_id = :id and role = 'owner'").param("id", OTHER_TEACHER).update()
            jdbc.sql("update user_roles set left_at = null where user_id = :id").param("id", OTHER_TEACHER).update()
        }
    }

    @Test
    fun `a login with no school gets 403`() {
        call("/test/caller", NO_SCHOOL).refused(403, Caller.NO_ROLE)
    }

    @Test
    fun `an unknown role gets 400`() {
        call("/test/caller", OWNER, "coordinator").refused(400, UserTokenArgumentResolver.UNKNOWN_ROLE)
    }

    @Test
    fun `each administrator is in their own school`() {
        val a = jdbc.sql("select id from schools where name = 'Educação Musical'").query(Long::class.java).single()
        val b = jdbc.sql("select id from schools where name = 'Escola B'").query(Long::class.java).single()
        call("/test/caller", OWNER).andExpect { jsonPath("$.schoolId") { value(a) } }
        call("/test/caller", OWNER_B).andExpect {
            jsonPath("$.schoolId") { value(b) }
            jsonPath("$.visibleProfiles") { value(1) }
        }
    }

    @Test
    fun `an id of another school answers as not found`() {
        call("/test/rooms/${roomOf("Educação Musical")}", OWNER_B).refused(404, "Sala não encontrada.")
        call("/test/rooms/${roomOf("Escola B")}", OWNER).refused(404, "Sala não encontrada.")
        call("/test/rooms/${roomOf("Escola B")}", OWNER_B).andExpect { status { isOk() } }
    }
}
