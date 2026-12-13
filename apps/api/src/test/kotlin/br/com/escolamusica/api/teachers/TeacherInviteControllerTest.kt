package br.com.escolamusica.api.teachers

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.FakeGoTrue
import org.junit.jupiter.api.BeforeEach
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.post
import java.util.UUID
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class TeacherInviteControllerTest : ApiTestBase() {

    @BeforeEach
    fun clean() {
        FakeGoTrue.reset()
    }

    private fun phone(): String = "5511${counter.incrementAndGet().toString().padStart(8, '0')}@tel.invalid"

    private fun teacher(name: String, login: UUID? = null): Long =
        jdbc.sql(
            """
            insert into teachers (name, payout_percentage, school_id, profile_id)
            values (:name, 50, (select id from schools where name = 'Educação Musical'), cast(:login as uuid))
            returning id
            """,
        ).param("name", name).param("login", login?.toString()).query(Long::class.java).single()

    private fun invite(user: UUID, teacher: Long, email: String, reset: Boolean = false): ResultActionsDsl =
        mockMvc.post("/teachers/$teacher/invite") {
            header("Authorization", "Bearer ${token(sub = user)}")
            contentType = MediaType.APPLICATION_JSON
            content = """{"email":"$email","reset":$reset}"""
        }

    private fun loginOf(teacher: Long): UUID? =
        jdbc.sql("select profile_id from teachers where id = :id").param("id", teacher).query(UUID::class.java).optional().orElse(null)

    @Test
    fun `a new phone gets a login, a code and is linked to the teacher as a teacher`() {
        val teacher = teacher("Convite Novo")
        val email = phone()
        invite(OWNER, teacher, email).andExpect {
            status { isOk() }
            jsonPath("$.code") { value("123456") }
            jsonPath("$.phoneChanged") { value(false) }
        }
        val login = assertNotNull(FakeGoTrue.byEmail(email))
        assertEquals(login.id, loginOf(teacher))
        assertEquals(true, login.metadata["needs_password"])
        assertEquals("Convite Novo", login.metadata["name"])
        assertEquals("teacher", jdbc.sql("select role::text from profiles where id = :id").param("id", login.id).query(String::class.java).single())
        assertEquals(
            1,
            jdbc.sql("select count(*) from user_roles where user_id = :id and role = 'teacher' and school_id = (select school_id from teachers where id = :t)")
                .param("id", login.id).param("t", teacher).query(Int::class.java).single(),
        )
    }

    @Test
    fun `the phone is trimmed and lowercased`() {
        val teacher = teacher("Convite Espaços")
        val email = phone()
        invite(OWNER, teacher, "  ${email.uppercase()} ").andExpect { status { isOk() } }
        assertNotNull(FakeGoTrue.byEmail(email))
    }

    @Test
    fun `an invalid phone is refused before anything is created`() {
        val teacher = teacher("Convite Inválido")
        invite(OWNER, teacher, "sem-arroba").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Informe o celular com DDD.") }
        }
        assertTrue(FakeGoTrue.calls.isEmpty())
    }

    @Test
    fun `a teacher gets 403 and the login service is not called`() {
        val teacher = teacher("Convite Proibido")
        invite(TEACHER, teacher, phone()).andExpect { status { isForbidden() } }
        invite(OTHER_TEACHER, teacher, phone()).andExpect { status { isForbidden() } }
        assertTrue(FakeGoTrue.calls.isEmpty())
        assertNull(loginOf(teacher))
    }

    @Test
    fun `the owner of another school gets 404 for this school's teacher`() {
        val teacher = teacher("Convite Outra Escola")
        invite(OWNER_B, teacher, phone()).andExpect {
            status { isNotFound() }
            jsonPath("$.message") { value("Professor não encontrado.") }
        }
        assertTrue(FakeGoTrue.calls.isEmpty())
    }

    @Test
    fun `an unknown teacher is 404`() {
        invite(OWNER, 987654321, phone()).andExpect { status { isNotFound() } }
    }

    @Test
    fun `a phone that is another teacher's login is refused`() {
        val email = phone()
        val other = UUID.randomUUID()
        FakeGoTrue.addUser(other, email)
        teacher("Dona do Login", login = other)
        val teacher = teacher("Quer o Mesmo Login")
        invite(OWNER, teacher, email).andExpect {
            status { isConflict() }
            jsonPath("$.message") { value("Esse celular já é o login de outro professor.") }
        }
        assertNull(loginOf(teacher))
    }

    @Test
    fun `inviting again gives a new code for the same login and removes nothing`() {
        val teacher = teacher("Convite Repetido")
        val email = phone()
        invite(OWNER, teacher, email).andExpect { status { isOk() } }
        val first = assertNotNull(FakeGoTrue.byEmail(email)).id
        invite(OWNER, teacher, email).andExpect { jsonPath("$.code") { value("123456") } }
        assertEquals(first, FakeGoTrue.byEmail(email)?.id)
        assertEquals(first, loginOf(teacher))
    }

    @Test
    fun `a mistyped phone that was never confirmed is dropped when the number changes`() {
        val teacher = teacher("Convite Errado")
        val wrong = phone()
        invite(OWNER, teacher, wrong).andExpect { status { isOk() } }
        val wrongId = assertNotNull(FakeGoTrue.byEmail(wrong)).id
        val right = phone()
        invite(OWNER, teacher, right).andExpect { jsonPath("$.code") { value("123456") } }
        assertNull(FakeGoTrue.user(wrongId))
        assertEquals(assertNotNull(FakeGoTrue.byEmail(right)).id, loginOf(teacher))
    }

    @Test
    fun `a teacher who already logs in keeps the login when the phone changes`() {
        val old = phone()
        val login = UUID.randomUUID()
        FakeGoTrue.addUser(login, old)
        val teacher = teacher("Troca de Celular", login = login)
        val new = phone()
        invite(OWNER, teacher, new).andExpect {
            status { isOk() }
            jsonPath("$.code") { value(null) }
            jsonPath("$.phoneChanged") { value(true) }
        }
        assertEquals(new, FakeGoTrue.user(login)?.email)
        assertEquals(login, loginOf(teacher))
    }

    @Test
    fun `changing to a phone with another login is refused`() {
        val login = UUID.randomUUID()
        FakeGoTrue.addUser(login, phone())
        val taken = phone()
        FakeGoTrue.addUser(UUID.randomUUID(), taken)
        val teacher = teacher("Troca Ocupada", login = login)
        invite(OWNER, teacher, taken).andExpect {
            status { isConflict() }
            jsonPath("$.message") { value("Esse celular já tem um login no app.") }
        }
    }

    @Test
    fun `a phone change before the password was created sends a new code for the new phone`() {
        val login = UUID.randomUUID()
        FakeGoTrue.addUser(login, phone(), needsPassword = true)
        val teacher = teacher("Troca Sem Senha", login = login)
        invite(OWNER, teacher, phone()).andExpect { jsonPath("$.code") { value("123456") } }
    }

    @Test
    fun `a confirmed login that already has a password is only linked, with no code`() {
        val email = "dono-que-ensina@example.com"
        val login = UUID.randomUUID()
        FakeGoTrue.addUser(login, email)
        val teacher = teacher("Já Tem Senha")
        invite(OWNER, teacher, email).andExpect {
            status { isOk() }
            jsonPath("$.code") { value(null) }
        }
        assertEquals(login, loginOf(teacher))
    }

    @Test
    fun `a confirmed login that never created a password gets a recovery code`() {
        val email = phone()
        val login = UUID.randomUUID()
        FakeGoTrue.addUser(login, email, needsPassword = true)
        val teacher = teacher("Sem Senha Ainda")
        invite(OWNER, teacher, email).andExpect { jsonPath("$.code") { value("123456") } }
    }

    @Test
    fun `resetting the password of a teacher's own phone login sends a code and asks for a new password`() {
        val email = phone()
        val login = UUID.randomUUID()
        FakeGoTrue.addUser(login, email)
        val teacher = teacher("Esqueceu a Senha", login = login)
        invite(OWNER, teacher, email, reset = true).andExpect { jsonPath("$.code") { value("123456") } }
        assertEquals(true, FakeGoTrue.user(login)?.metadata?.get("needs_password"))
        assertEquals(login, loginOf(teacher))
    }

    @Test
    fun `a login that belongs to another school is refused and not linked`() {
        val teacher = teacher("Convite Login Alheio")
        FakeGoTrue.addUser(OWNER_B, "dono-b@example.com")
        invite(OWNER, teacher, "dono-b@example.com").andExpect {
            status { isConflict() }
            jsonPath("$.message") { value("Esse login já pertence a outra escola.") }
        }
        assertNull(loginOf(teacher))
    }

    @Test
    fun `a request without a token is 401`() {
        mockMvc.post("/teachers/1/invite") {
            contentType = MediaType.APPLICATION_JSON
            content = """{"email":"a@b.co"}"""
        }.andExpect { status { isUnauthorized() } }
    }

    private companion object {
        val counter = java.util.concurrent.atomic.AtomicInteger()
    }
}
