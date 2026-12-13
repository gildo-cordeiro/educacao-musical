package br.com.escolamusica.api

import com.nimbusds.jose.JWSAlgorithm
import com.nimbusds.jose.JWSHeader
import com.nimbusds.jose.crypto.ECDSASigner
import com.nimbusds.jose.crypto.MACSigner
import com.nimbusds.jose.jwk.Curve
import com.nimbusds.jose.jwk.gen.ECKeyGenerator
import com.nimbusds.jwt.JWTClaimsSet
import com.nimbusds.jwt.PlainJWT
import com.nimbusds.jwt.SignedJWT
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
        mockMvc.get("/profile").andExpect { status { isUnauthorized() } }
    }

    @Test
    fun `a valid token is accepted`() {
        getProfile(token()).andExpect { status { isOk() } }
    }

    @Test
    fun `garbage is refused`() {
        getProfile("not-a-token").andExpect { status { isUnauthorized() } }
    }

    @Test
    fun `a token signed with another key is refused`() {
        val otherKey = ECKeyGenerator(Curve.P_256).keyID("test-key").generate()
        getProfile(token(key = otherKey)).andExpect { status { isUnauthorized() } }
    }

    @Test
    fun `an expired token is refused`() {
        getProfile(token(expiresAt = Instant.now().minusSeconds(3600))).andExpect { status { isUnauthorized() } }
    }

    @Test
    fun `a token from another issuer is refused`() {
        getProfile(token(issuer = "https://other-project.supabase.co/auth/v1")).andExpect { status { isUnauthorized() } }
    }

    @Test
    fun `a token for another audience is refused`() {
        getProfile(token(audience = "anon")).andExpect { status { isUnauthorized() } }
    }

    @Test
    fun `a token without a subject is refused`() {
        getProfile(token(sub = null)).andExpect { status { isUnauthorized() } }
    }

    @Test
    fun `a token whose subject is not a user id is refused`() {
        val claims = JWTClaimsSet.Builder(SignedJWT.parse(token()).jwtClaimsSet).subject("service").build()
        val jwt = SignedJWT(JWSHeader.Builder(JWSAlgorithm.ES256).keyID(signingKey.keyID).build(), claims)
        jwt.sign(ECDSASigner(signingKey))
        getProfile(jwt.serialize()).andExpect { status { isUnauthorized() } }
    }

    @Test
    fun `a token signed with a shared secret (HS256) is refused`() {
        val claims = SignedJWT.parse(token()).jwtClaimsSet
        val jwt = SignedJWT(JWSHeader(JWSAlgorithm.HS256), claims)
        jwt.sign(MACSigner(ByteArray(32) { 7 }))
        getProfile(jwt.serialize()).andExpect { status { isUnauthorized() } }
    }

    @Test
    fun `an unsigned token is refused`() {
        val claims = SignedJWT.parse(token()).jwtClaimsSet
        getProfile(PlainJWT(claims).serialize()).andExpect { status { isUnauthorized() } }
    }

    private fun getProfile(token: String) = mockMvc.get("/profile") { header("Authorization", "Bearer $token") }
}
