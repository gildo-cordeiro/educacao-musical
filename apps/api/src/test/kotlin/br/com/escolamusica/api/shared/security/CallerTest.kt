package br.com.escolamusica.api.shared.security

import br.com.escolamusica.api.shared.web.BadRequestException
import br.com.escolamusica.api.shared.web.ForbiddenException
import org.junit.jupiter.api.Test
import java.util.UUID
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

class CallerTest {

    private val id = UUID.randomUUID()

    @Test
    fun `the owner passes requireOwner`() {
        Caller(id, Role.OWNER, 1).requireOwner()
    }

    @Test
    fun `a teacher is refused by requireOwner with a message in Portuguese`() {
        val error = assertFailsWith<ForbiddenException> { Caller(id, Role.TEACHER, 1).requireOwner() }
        assertEquals("Só o administrador da escola pode fazer isso.", error.message)
    }

    @Test
    fun `roles are read from the database's names`() {
        assertEquals(Role.OWNER, Role.of("owner"))
        assertEquals(Role.TEACHER, Role.of("teacher"))
    }

    @Test
    fun `the active role is the one requested, or the only one held`() {
        assertEquals(Role.TEACHER, Caller.resolve(id, setOf(Role.OWNER, Role.TEACHER), 1, Role.TEACHER).role)
        assertEquals(Role.OWNER, Caller.resolve(id, setOf(Role.OWNER), 1, null).role)
    }

    @Test
    fun `two roles and none requested is a bad request`() {
        val error = assertFailsWith<BadRequestException> { Caller.resolve(id, setOf(Role.OWNER, Role.TEACHER), 1, null) }
        assertEquals(Caller.CHOOSE_ROLE, error.message)
    }

    @Test
    fun `a role not held, or no role or school, is forbidden`() {
        assertEquals(Caller.ROLE_NOT_HELD, assertFailsWith<ForbiddenException> { Caller.resolve(id, setOf(Role.TEACHER), 1, Role.OWNER) }.message)
        assertEquals(Caller.NO_ROLE, assertFailsWith<ForbiddenException> { Caller.resolve(id, emptySet(), 1, Role.OWNER) }.message)
        assertEquals(Caller.NO_ROLE, assertFailsWith<ForbiddenException> { Caller.resolve(id, setOf(Role.OWNER), null, null) }.message)
    }
}
