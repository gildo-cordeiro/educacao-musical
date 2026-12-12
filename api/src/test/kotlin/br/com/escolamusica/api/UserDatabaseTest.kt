package br.com.escolamusica.api

import org.junit.jupiter.api.Test
import org.springframework.beans.factory.annotation.Autowired
import org.springframework.security.oauth2.jwt.JwtDecoder
import org.springframework.test.web.servlet.get
import kotlin.test.assertEquals

class UserDatabaseTest : ApiTestBase() {

    @Autowired
    lateinit var userDatabase: UserDatabase

    @Autowired
    lateinit var jwtDecoder: JwtDecoder

    @Test
    fun `me returns the owner's profile`() {
        mockMvc.get("/me") { header("Authorization", "Bearer ${token(sub = OWNER)}") }.andExpect {
            status { isOk() }
            jsonPath("$.id") { value(OWNER.toString()) }
            jsonPath("$.role") { value("owner") }
        }
    }

    @Test
    fun `me returns the teacher's profile`() {
        mockMvc.get("/me") { header("Authorization", "Bearer ${token(sub = TEACHER)}") }.andExpect {
            status { isOk() }
            jsonPath("$.name") { value("Ana") }
            jsonPath("$.role") { value("teacher") }
        }
    }

    @Test
    fun `work runs as authenticated, with the token's user`() {
        val (role, uid) = userDatabase.asUser(jwtDecoder.decode(token(sub = TEACHER))) { sql ->
            sql.sql("select current_user::text as role, auth.uid()::text as uid")
                .query { rs, _ -> rs.getString("role") to rs.getString("uid") }
                .single()
        }
        assertEquals("authenticated", role)
        assertEquals(TEACHER.toString(), uid)
    }

    @Test
    fun `RLS applies to the user's work`() {
        val visible = userDatabase.asUser(jwtDecoder.decode(token(sub = TEACHER))) { sql ->
            sql.sql("select count(*) from profiles").query(Long::class.java).single()
        }
        assertEquals(1L, visible, "a teacher reads only their own profile")
    }

    @Test
    fun `the role and claims end with the transaction`() {
        userDatabase.asUser(jwtDecoder.decode(token(sub = TEACHER))) { }
        val role = jdbc.sql("select current_user::text").query(String::class.java).single()
        val sub = jdbc.sql("select coalesce(current_setting('request.jwt.claim.sub', true), '')").query(String::class.java).single()
        assertEquals("postgres", role)
        assertEquals("", sub)
    }
}
