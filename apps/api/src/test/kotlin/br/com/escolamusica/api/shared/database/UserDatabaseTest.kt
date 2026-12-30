package br.com.escolamusica.api.shared.database

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.shared.security.Role
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.ForbiddenException
import org.junit.jupiter.api.Test
import org.springframework.beans.factory.annotation.Autowired
import org.springframework.security.oauth2.jwt.JwtDecoder
import org.springframework.transaction.support.TransactionTemplate
import java.util.UUID
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNotNull

class UserDatabaseTest : ApiTestBase() {

    @Autowired
    lateinit var userDatabase: UserDatabase

    @Autowired
    lateinit var jwtDecoder: JwtDecoder

    @Autowired
    lateinit var transactions: TransactionTemplate

    private fun tokenOf(user: UUID) = UserToken.from(jwtDecoder.decode(token(sub = user)))

    @Test
    fun `work runs as authenticated, with the token's user and claims`() {
        val seen = userDatabase.asUser(tokenOf(TEACHER)) { sql ->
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
    fun `work runs with the 8 second statement timeout, which ends with the transaction`() {
        val before = transactions.execute { jdbc.sql("select current_setting('statement_timeout')").query(String::class.java).single() }
        val inside = userDatabase.asUser(tokenOf(TEACHER)) { sql ->
            sql.sql("select current_setting('statement_timeout')").query(String::class.java).single()
        }
        assertEquals("8s", inside)
        val after = transactions.execute { jdbc.sql("select current_setting('statement_timeout')").query(String::class.java).single() }
        assertEquals(before, after)
    }

    @Test
    fun `RLS applies to the user's work`() {
        val visible = userDatabase.asUser(tokenOf(TEACHER)) { sql ->
            sql.sql("select count(*) from profiles").query(Long::class.java).single()
        }
        assertEquals(1L, visible, "a teacher reads only their own profile")
    }

    @Test
    fun `the caller is the token's user, with the role and school from the database`() {
        val owner = userDatabase.asUser(tokenOf(OWNER)) { it.caller }
        val teacher = userDatabase.asUser(tokenOf(TEACHER)) { it.caller }
        assertEquals(OWNER, owner.userId)
        assertEquals(Role.OWNER, owner.role)
        assertNotNull(owner.schoolId)
        assertEquals(TEACHER, teacher.userId)
        assertEquals(Role.TEACHER, teacher.role)
        assertEquals(owner.schoolId, teacher.schoolId)
    }

    @Test
    fun `the requested role reaches the database like Supabase's request headers`() {
        val token = UserToken.from(jwtDecoder.decode(token(sub = OWNER_WHO_TEACHES)), Role.TEACHER)
        val seen = userDatabase.asUser(token) { sql ->
            sql.sql("select current_setting('request.headers', true)::json ->> 'x-role' as header, is_owner() as owner")
                .query().singleRow()
        }
        assertEquals("teacher", seen["header"])
        assertEquals(false, seen["owner"])
    }

    @Test
    fun `a login without a profile is no caller`() {
        assertFailsWith<ForbiddenException> {
            userDatabase.asUser(tokenOf(UUID.fromString("00000000-0000-0000-0000-0000000000ff"))) { it.caller }
        }
    }

    @Test
    fun `a UserSql refuses to query after its transaction ends`() {
        val escaped = userDatabase.asUser(tokenOf(TEACHER)) { it }
        assertFailsWith<IllegalStateException> { escaped.sql("select 1").query().singleRow() }
        assertFailsWith<IllegalStateException> { escaped.caller }
    }

    @Test
    fun `the role and claims end with the transaction`() {
        userDatabase.asUser(tokenOf(TEACHER)) { }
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
            transactions.execute { userDatabase.asUser(tokenOf(OWNER)) { } }
        }
    }
}
