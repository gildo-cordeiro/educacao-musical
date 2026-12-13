package br.com.escolamusica.api.notifications

import br.com.escolamusica.api.ApiTestBase
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.delete
import org.springframework.test.web.servlet.get
import org.springframework.test.web.servlet.put
import java.util.UUID
import kotlin.test.assertEquals

class NotificationControllerTest : ApiTestBase() {

    private fun publicKey(user: UUID) = mockMvc.get("/push/public-key") {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    private fun subscribe(user: UUID, endpoint: String) = mockMvc.put("/push/subscription") {
        header("Authorization", "Bearer ${token(sub = user)}")
        contentType = MediaType.APPLICATION_JSON
        content = """{"endpoint":"$endpoint","p256dh":"chave","auth":"segredo"}"""
    }

    private fun unsubscribe(user: UUID, endpoint: String) = mockMvc.delete("/push/subscription") {
        header("Authorization", "Bearer ${token(sub = user)}")
        param("endpoint", endpoint)
    }

    private fun owners(endpoint: String): List<UUID> =
        jdbc.sql("select user_id from push_subscriptions where endpoint = :e").param("e", endpoint).query(UUID::class.java).list()

    @Test
    fun `any logged in user gets the same public key, created on first use`() {
        val first = publicKey(OWNER).andExpect {
            status { isOk() }
            jsonPath("$.publicKey") { isString() }
        }.andReturn().response.contentAsString
        publicKey(TEACHER).andExpect { content { json(first) } }
        assertEquals(1, jdbc.sql("select count(*) from push_keys").query(Int::class.java).single())
        assertEquals(87, requireNotNull(Regex("\"publicKey\":\"([^\"]+)\"").find(first)).groupValues[1].length)
    }

    @Test
    fun `the public key needs a login`() {
        mockMvc.get("/push/public-key").andExpect { status { isUnauthorized() } }
    }

    @Test
    fun `a subscription is saved for the caller and moves to the next login on the same phone`() {
        val endpoint = "https://push.example/inscricao-1"
        subscribe(OWNER, endpoint).andExpect { status { isNoContent() } }
        assertEquals(listOf(OWNER), owners(endpoint))
        subscribe(TEACHER, endpoint).andExpect { status { isNoContent() } }
        assertEquals(listOf(TEACHER), owners(endpoint))
    }

    @Test
    fun `a subscription needs an https address and its keys`() {
        subscribe(OWNER, "http://push.example/x").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Este navegador não enviou os dados das notificações.") }
        }
        mockMvc.put("/push/subscription") {
            header("Authorization", "Bearer ${token(sub = OWNER)}")
            contentType = MediaType.APPLICATION_JSON
            content = """{"endpoint":"https://push.example/y","p256dh":" ","auth":"a"}"""
        }.andExpect { status { isBadRequest() } }
    }

    @Test
    fun `removing a subscription only removes the caller's`() {
        val endpoint = "https://push.example/inscricao-2"
        subscribe(OWNER, endpoint)
        unsubscribe(TEACHER, endpoint).andExpect { status { isNoContent() } }
        assertEquals(listOf(OWNER), owners(endpoint))
        unsubscribe(OWNER, endpoint).andExpect { status { isNoContent() } }
        assertEquals(emptyList(), owners(endpoint))
    }
}
