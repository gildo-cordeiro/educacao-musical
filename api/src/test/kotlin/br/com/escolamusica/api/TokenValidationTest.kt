package br.com.escolamusica.api

import com.nimbusds.jose.jwk.Curve
import com.nimbusds.jose.jwk.gen.ECKeyGenerator
import org.junit.jupiter.api.Test
import org.springframework.test.web.servlet.get
import java.time.Instant

class TokenValidationTest : ApiTestBase() {

    @Test
    fun `health needs no login`() {
        mockMvc.get("/actuator/health").andExpect {
            status { isOk() }
            jsonPath("$.status") { value("UP") }
        }
    }

    @Test
    fun `no token is refused`() {
        mockMvc.get("/me").andExpect { status { isUnauthorized() } }
    }

    @Test
    fun `a valid token is accepted`() {
        getMe(token()).andExpect { status { isOk() } }
    }

    @Test
    fun `garbage is refused`() {
        getMe("not-a-token").andExpect { status { isUnauthorized() } }
    }

    @Test
    fun `a token signed with another key is refused`() {
        val otherKey = ECKeyGenerator(Curve.P_256).keyID("test-key").generate()
        getMe(token(key = otherKey)).andExpect { status { isUnauthorized() } }
    }

    @Test
    fun `an expired token is refused`() {
        getMe(token(expiresAt = Instant.now().minusSeconds(3600))).andExpect { status { isUnauthorized() } }
    }

    @Test
    fun `a token from another issuer is refused`() {
        getMe(token(issuer = "https://other-project.supabase.co/auth/v1")).andExpect { status { isUnauthorized() } }
    }

    @Test
    fun `a token for another audience is refused`() {
        getMe(token(audience = "anon")).andExpect { status { isUnauthorized() } }
    }

    @Test
    fun `a token without a subject is refused`() {
        getMe(token(sub = null)).andExpect { status { isUnauthorized() } }
    }

    private fun getMe(token: String) = mockMvc.get("/me") { header("Authorization", "Bearer $token") }
}
