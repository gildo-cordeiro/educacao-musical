package br.com.escolamusica.api.recovery

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.FakeBrevo
import br.com.escolamusica.api.FakeGoTrue
import org.junit.jupiter.api.BeforeEach
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.post
import java.util.UUID
import java.util.concurrent.atomic.AtomicInteger
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertTrue

class PasswordResetControllerTest : ApiTestBase() {

    @BeforeEach
    fun clean() {
        FakeGoTrue.reset()
        FakeBrevo.reset()
    }

    private fun nextIp() = "10.20.${counter.incrementAndGet() / 250}.${counter.get() % 250}"

    private fun phone(): String = "5584${counter.incrementAndGet().toString().padStart(9, '0')}@tel.invalid"

    private fun request(login: String, ip: String = nextIp()): ResultActionsDsl =
        mockMvc.post("/password-reset/request") {
            header("X-Forwarded-For", "203.0.113.9, $ip")
            contentType = MediaType.APPLICATION_JSON
            content = """{"login":"$login"}"""
        }

    private fun confirm(token: String, password: String, ip: String = nextIp()): ResultActionsDsl =
        mockMvc.post("/password-reset/confirm") {
            header("X-Forwarded-For", ip)
            contentType = MediaType.APPLICATION_JSON
            content = """{"token":"$token","password":"$password"}"""
        }

    private fun profileEmail(user: UUID, email: String?, confirmed: Boolean) {
        if (email == null) return
        jdbc.sql("insert into profile_emails (user_id, email, confirmed_at) values (:id, :email, case when :confirmed then now() else null end)")
            .param("id", user).param("email", email).param("confirmed", confirmed).update()
    }

    private fun phoneUser(password: String? = "senha-antiga"): Pair<UUID, String> {
        val id = UUID.randomUUID()
        val login = phone()
        FakeGoTrue.addUser(id, login, password = password)
        return id to login
    }

    private fun digits(login: String) = login.substringBefore('@').removePrefix("55")

    @Test
    fun `a phone login with a confirmed e-mail gets a one-time link there`() {
        val (id, login) = phoneUser()
        profileEmail(id, "pessoa-${id}@example.com", confirmed = true)
        request("(${digits(login).take(2)}) ${digits(login).drop(2)}").andExpect { status { isAccepted() } }
        val mail = FakeBrevo.await(1).single()
        assertEquals("pessoa-$id@example.com", mail.to)
        assertTrue(mail.text.contains("https://site.example/redefinir-senha?token="))
        assertNotNull(mail.token)
        assertEquals(1, jdbc.sql("select count(*) from password_reset_tokens where user_id = :id and purpose = 'reset'").param("id", id).query(Int::class.java).single())
    }

    @Test
    fun `an e-mail login gets the link at the login e-mail`() {
        val id = UUID.randomUUID()
        val email = "dono-$id@example.com"
        FakeGoTrue.addUser(id, email)
        request(email.uppercase()).andExpect { status { isAccepted() } }
        assertEquals(email, FakeBrevo.await(1).single().to)
    }

    @Test
    fun `an unknown login, a phone without e-mail and an unconfirmed e-mail get the same answer and no message`() {
        val (withoutMail, loginWithoutMail) = phoneUser()
        val (unconfirmed, loginUnconfirmed) = phoneUser()
        profileEmail(unconfirmed, "nao-confirmado-$unconfirmed@example.com", confirmed = false)
        request("unknown-${UUID.randomUUID()}@example.com").andExpect { status { isAccepted() } }
        request(loginWithoutMail).andExpect { status { isAccepted() } }
        request(loginUnconfirmed).andExpect { status { isAccepted() } }
        assertTrue(FakeBrevo.quiet().isEmpty())
        assertEquals(0, jdbc.sql("select count(*) from password_reset_tokens where user_id in (:a, :b)").param("a", withoutMail).param("b", unconfirmed).query(Int::class.java).single())
    }

    @Test
    fun `a login that is neither an e-mail nor a phone is refused`() {
        request("abc").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Informe um e-mail ou um celular com DDD.") }
        }
        request("").andExpect { status { isBadRequest() } }
    }

    @Test
    fun `asking again within a minute sends nothing new`() {
        val (id, login) = phoneUser()
        profileEmail(id, "dupla-$id@example.com", confirmed = true)
        request(login).andExpect { status { isAccepted() } }
        FakeBrevo.await(1)
        request(login).andExpect { status { isAccepted() } }
        assertEquals(1, FakeBrevo.quiet().size)
    }

    @Test
    fun `the eleventh request from the same address in an hour is refused`() {
        val ip = nextIp()
        repeat(10) { request("a$it@example.com", ip).andExpect { status { isAccepted() } } }
        request("a11@example.com", ip).andExpect { status { isTooManyRequests() } }
    }

    @Test
    fun `the sixth request for the same login in an hour is refused, whatever the address`() {
        val login = "mesmo-login@example.com"
        repeat(5) { request(login).andExpect { status { isAccepted() } } }
        request(login).andExpect { status { isTooManyRequests() } }
    }

    @Test
    fun `only the hash of the link is stored`() {
        val (id, login) = phoneUser()
        profileEmail(id, "hash-$id@example.com", confirmed = true)
        request(login).andExpect { status { isAccepted() } }
        val token = assertNotNull(FakeBrevo.await(1).single().token)
        val stored = jdbc.sql("select token_hash from password_reset_tokens where user_id = :id").param("id", id).query(String::class.java).single()
        assertTrue(stored != token && stored.length == 64)
    }

    @Test
    fun `the link sets the new password once, keeps the login and ends the sessions`() {
        val (id, login) = phoneUser()
        profileEmail(id, "troca-$id@example.com", confirmed = true)
        jdbc.sql("insert into auth.sessions (user_id) values (:id)").param("id", id).update()
        request(login).andExpect { status { isAccepted() } }
        val token = assertNotNull(FakeBrevo.await(1).single().token)

        confirm(token, "senha-nova-1").andExpect { status { isNoContent() } }
        assertEquals("senha-nova-1", FakeGoTrue.user(id)?.password)
        assertEquals(false, FakeGoTrue.user(id)?.metadata?.get("needs_password"))
        assertEquals(0, jdbc.sql("select count(*) from auth.sessions where user_id = :id").param("id", id).query(Int::class.java).single())

        confirm(token, "senha-nova-2").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Este link venceu ou já foi usado. Peça um novo.") }
        }
        assertEquals("senha-nova-1", FakeGoTrue.user(id)?.password)
    }

    @Test
    fun `a wrong, expired or short link and password are refused`() {
        confirm("nao-existe", "senha-nova").andExpect { status { isBadRequest() } }
        confirm("qualquer", "123").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Use pelo menos 6 caracteres.") }
        }
        val (id, login) = phoneUser()
        profileEmail(id, "vencido-$id@example.com", confirmed = true)
        request(login).andExpect { status { isAccepted() } }
        val token = assertNotNull(FakeBrevo.await(1).single().token)
        jdbc.sql("update password_reset_tokens set expires_at = now() - interval '1 minute' where user_id = :id").param("id", id).update()
        confirm(token, "senha-nova").andExpect { status { isBadRequest() } }
        assertEquals("senha-antiga", FakeGoTrue.user(id)?.password)
    }

    @Test
    fun `the same password is explained and the link still works afterwards`() {
        val (id, login) = phoneUser(password = "mesma-senha")
        profileEmail(id, "mesma-$id@example.com", confirmed = true)
        request(login).andExpect { status { isAccepted() } }
        val token = assertNotNull(FakeBrevo.await(1).single().token)
        confirm(token, "mesma-senha").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("A senha nova precisa ser diferente da atual.") }
        }
        confirm(token, "outra-senha").andExpect { status { isNoContent() } }
        assertEquals("outra-senha", FakeGoTrue.user(id)?.password)
    }

    @Test
    fun `a link for one login does not change another`() {
        val (first, firstLogin) = phoneUser()
        val (second, _) = phoneUser()
        profileEmail(first, "primeiro-$first@example.com", confirmed = true)
        request(firstLogin).andExpect { status { isAccepted() } }
        val token = assertNotNull(FakeBrevo.await(1).single().token)
        confirm(token, "senha-do-primeiro").andExpect { status { isNoContent() } }
        assertEquals("senha-antiga", FakeGoTrue.user(second)?.password)
    }

    private companion object {
        val counter = AtomicInteger(1000)
    }
}
