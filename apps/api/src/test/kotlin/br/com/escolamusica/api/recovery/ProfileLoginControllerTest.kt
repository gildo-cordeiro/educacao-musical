package br.com.escolamusica.api.recovery

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.FakeBrevo
import br.com.escolamusica.api.FakeGoTrue
import org.junit.jupiter.api.BeforeEach
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.get
import org.springframework.test.web.servlet.post
import org.springframework.test.web.servlet.put
import java.util.UUID
import java.util.concurrent.atomic.AtomicInteger
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class ProfileLoginControllerTest : ApiTestBase() {

    @BeforeEach
    fun clean() {
        FakeGoTrue.reset()
        FakeBrevo.reset()
    }

    private fun phone(): String = "5585${counter.incrementAndGet().toString().padStart(9, '0')}@tel.invalid"

    private fun phoneUser(password: String = "minha-senha"): Pair<UUID, String> {
        val id = UUID.randomUUID()
        val login = phone()
        FakeGoTrue.addUser(id, login, password = password)
        return id to login
    }

    private fun emailUser(password: String = "minha-senha"): Pair<UUID, String> {
        val id = UUID.randomUUID()
        val login = "login-$id@example.com"
        FakeGoTrue.addUser(id, login, password = password)
        return id to login
    }

    private fun bearer(user: UUID) = "Bearer ${token(sub = user)}"

    private fun putJson(path: String, user: UUID, body: String): ResultActionsDsl = mockMvc.put(path) {
        header("Authorization", bearer(user))
        contentType = MediaType.APPLICATION_JSON
        content = body
    }

    private fun confirm(token: String): ResultActionsDsl = mockMvc.post("/profile/email/confirm") {
        header("X-Forwarded-For", "10.30.${counter.incrementAndGet() % 250}.${counter.get() / 250}")
        contentType = MediaType.APPLICATION_JSON
        content = """{"token":"$token"}"""
    }

    private fun emailOf(user: UUID): ResultActionsDsl = mockMvc.get("/profile/email") { header("Authorization", bearer(user)) }

    @Test
    fun `a phone login sees no e-mail yet and an e-mail login sees its own`() {
        val (phoneId, _) = phoneUser()
        emailOf(phoneId).andExpect {
            status { isOk() }
            jsonPath("$.email") { value(null) }
            jsonPath("$.confirmed") { value(false) }
            jsonPath("$.viaPhone") { value(true) }
        }
        val (emailId, login) = emailUser()
        emailOf(emailId).andExpect {
            status { isOk() }
            jsonPath("$.email") { value(login) }
            jsonPath("$.confirmed") { value(true) }
            jsonPath("$.viaPhone") { value(false) }
        }
    }

    @Test
    fun `a phone login registers an e-mail with the current password and it counts after the link`() {
        val (id, _) = phoneUser()
        val address = "contato-$id@example.com"
        putJson("/profile/email", id, """{"email":"  ${address.uppercase()} ","currentPassword":"errada"}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("A senha atual não confere.") }
        }
        assertTrue(FakeBrevo.quiet().isEmpty())

        putJson("/profile/email", id, """{"email":"  ${address.uppercase()} ","currentPassword":"minha-senha"}""").andExpect { status { isAccepted() } }
        val mail = FakeBrevo.await(1).single()
        assertEquals(address, mail.to)
        assertTrue(mail.text.contains("https://site.example/confirmar-email?token="))
        emailOf(id).andExpect {
            jsonPath("$.email") { value(address) }
            jsonPath("$.confirmed") { value(false) }
        }

        confirm(assertNotNull(mail.token)).andExpect { status { isNoContent() } }
        emailOf(id).andExpect { jsonPath("$.confirmed") { value(true) } }
        confirm(assertNotNull(mail.token)).andExpect { status { isBadRequest() } }
    }

    @Test
    fun `changing the e-mail again makes it unconfirmed until the new link is used`() {
        val (id, _) = phoneUser()
        jdbc.sql("insert into profile_emails (user_id, email, confirmed_at) values (:id, :email, now())")
            .param("id", id).param("email", "antigo-$id@example.com").update()
        putJson("/profile/email", id, """{"email":"novo-$id@example.com","currentPassword":"minha-senha"}""").andExpect { status { isAccepted() } }
        emailOf(id).andExpect {
            jsonPath("$.email") { value("novo-$id@example.com") }
            jsonPath("$.confirmed") { value(false) }
        }
        confirm(assertNotNull(FakeBrevo.await(1).single().token)).andExpect { status { isNoContent() } }
        emailOf(id).andExpect { jsonPath("$.confirmed") { value(true) } }
    }

    @Test
    fun `a second request within a minute is refused`() {
        val (id, _) = phoneUser()
        putJson("/profile/email", id, """{"email":"um-$id@example.com","currentPassword":"minha-senha"}""").andExpect { status { isAccepted() } }
        putJson("/profile/email", id, """{"email":"dois-$id@example.com","currentPassword":"minha-senha"}""").andExpect {
            status { isTooManyRequests() }
            jsonPath("$.message") { value("Espere 1 minuto para pedir de novo.") }
        }
    }

    @Test
    fun `an e-mail login changes its login only after the link in the new address`() {
        val (id, login) = emailUser()
        val address = "novo-login-$id@example.com"
        putJson("/profile/email", id, """{"email":"$address","currentPassword":"minha-senha"}""").andExpect { status { isAccepted() } }
        val mail = FakeBrevo.await(1).single()
        assertEquals(address, mail.to)
        assertEquals(login, FakeGoTrue.user(id)?.email)

        confirm(assertNotNull(mail.token)).andExpect { status { isNoContent() } }
        assertEquals(address, FakeGoTrue.user(id)?.email)
        confirm(assertNotNull(mail.token)).andExpect { status { isBadRequest() } }
    }

    @Test
    fun `an e-mail that already is another login is refused`() {
        val (id, _) = emailUser()
        val (_, other) = emailUser()
        putJson("/profile/email", id, """{"email":"$other","currentPassword":"minha-senha"}""").andExpect {
            status { isConflict() }
            jsonPath("$.message") { value("Esse e-mail já tem um login no app.") }
        }
        assertTrue(FakeBrevo.quiet().isEmpty())
    }

    @Test
    fun `an invalid e-mail is refused`() {
        val (id, _) = phoneUser()
        putJson("/profile/email", id, """{"email":"sem-arroba","currentPassword":"minha-senha"}""").andExpect { status { isBadRequest() } }
    }

    @Test
    fun `the phone login moves to the new number with the current password and keeps the teacher's contact in step`() {
        val (id, login) = phoneUser()
        jdbc.sql(
            """
            insert into teachers (name, payout_percentage, phone, profile_id, school_id)
            values ('Muda Número', 50, '(85) 0000-0000', :id, (select id from schools where name = 'Educação Musical'))
            """,
        ).param("id", id).update()
        val newLogin = phone()

        putJson("/profile/phone", id, """{"phone":"${newLogin.substringBefore('@')}","currentPassword":"errada"}""").andExpect { status { isBadRequest() } }
        assertEquals(login, FakeGoTrue.user(id)?.email)

        putJson("/profile/phone", id, """{"phone":"${newLogin.substringBefore('@')}","currentPassword":"minha-senha"}""").andExpect { status { isNoContent() } }
        assertEquals(newLogin, FakeGoTrue.user(id)?.email)
        val national = newLogin.substringBefore('@').removePrefix("55")
        assertEquals(
            "(${national.take(2)}) ${national.drop(2).take(5)}-${national.drop(7)}",
            jdbc.sql("select phone from teachers where profile_id = :id").param("id", id).query(String::class.java).single(),
        )
    }

    @Test
    fun `a phone that already is another login is refused and nothing changes`() {
        val (id, login) = phoneUser()
        val (_, other) = phoneUser()
        putJson("/profile/phone", id, """{"phone":"${other.substringBefore('@')}","currentPassword":"minha-senha"}""").andExpect {
            status { isConflict() }
            jsonPath("$.message") { value("Esse celular já tem um login no app.") }
        }
        assertEquals(login, FakeGoTrue.user(id)?.email)
    }

    @Test
    fun `a malformed phone and an e-mail login on the phone route are refused`() {
        val (id, _) = phoneUser()
        putJson("/profile/phone", id, """{"phone":"123","currentPassword":"minha-senha"}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Informe o celular com DDD.") }
        }
        val (emailId, _) = emailUser()
        putJson("/profile/phone", emailId, """{"phone":"(85) 99999-0000","currentPassword":"minha-senha"}""").andExpect { status { isBadRequest() } }
    }

    @Test
    fun `the routes need a login, except the link confirmation`() {
        mockMvc.get("/profile/email").andExpect { status { isUnauthorized() } }
        mockMvc.put("/profile/phone") {
            contentType = MediaType.APPLICATION_JSON
            content = """{"phone":"85999990000","currentPassword":"x"}"""
        }.andExpect { status { isUnauthorized() } }
        confirm("qualquer-coisa").andExpect { status { isBadRequest() } }
        assertNull(FakeGoTrue.byEmail("qualquer"))
    }

    private companion object {
        val counter = AtomicInteger(5000)
    }
}
