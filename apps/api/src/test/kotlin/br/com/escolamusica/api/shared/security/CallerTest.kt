package br.com.escolamusica.api.shared.security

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
}
