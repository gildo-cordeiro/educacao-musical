package br.com.escolamusica.api

import org.junit.jupiter.api.Test
import org.springframework.beans.factory.annotation.Autowired
import org.springframework.security.oauth2.jwt.JwtDecoder
import org.springframework.test.web.servlet.get
import org.springframework.transaction.support.TransactionTemplate
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

class UserDatabaseTest : ApiTestBase() {

    @Autowired
    lateinit var userDatabase: UserDatabase

    @Autowired
    lateinit var jwtDecoder: JwtDecoder

    @Autowired
    lateinit var transactions: TransactionTemplate

    @Test
    fun `me returns the owner's profile`() {
        mockMvc.get("/me") { header("Authorization", "Bearer ${token(sub = OWNER)}") }.andExpect {
            status { isOk() }
            jsonPath("$.id") { value(OWNER.toString()) }
            jsonPath("$.role") { value("owner") }
            jsonPath("$.schoolName") { value("Educação Musical") }
        }
    }

    @Test
    fun `me returns the teacher's profile`() {
        mockMvc.get("/me") { header("Authorization", "Bearer ${token(sub = TEACHER)}") }.andExpect {
            status { isOk() }
            jsonPath("$.name") { value("Ana") }
            jsonPath("$.role") { value("teacher") }
            jsonPath("$.schoolName") { value("Educação Musical") }
        }
    }

    @Test
    fun `work runs as authenticated, with the token's user and claims`() {
        val seen = userDatabase.asUser(jwtDecoder.decode(token(sub = TEACHER))) { sql ->
            sql.sql(
                """
                select current_user::text as role, auth.uid()::text as uid,
                       current_setting('request.jwt.claims', true)::jsonb ->> 'sub' as claims_sub,
                       current_setting('request.jwt.claims', true)::jsonb ->> 'role' as claims_role
                """,
            ).query().singleRow()
        }
        assertEquals("authenticated", seen["role"])
        assertEquals(TEACHER.toString(), seen["uid"])
        assertEquals(TEACHER.toString(), seen["claims_sub"])
        assertEquals("authenticated", seen["claims_role"])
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
        val claims = jdbc.sql("select coalesce(current_setting('request.jwt.claims', true), '')").query(String::class.java).single()
        assertEquals("postgres", role)
        assertEquals("", sub)
        assertEquals("", claims)
    }

    @Test
    fun `asUser refuses to run inside another transaction`() {
        assertFailsWith<IllegalStateException> {
            transactions.execute { userDatabase.asUser(jwtDecoder.decode(token())) { } }
        }
    }
}
