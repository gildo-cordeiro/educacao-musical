package br.com.escolamusica.api.notifications

import br.com.escolamusica.api.notifications.webpush.WebPushCrypto
import java.security.KeyPair
import java.security.Signature
import java.security.interfaces.ECPublicKey
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class WebPushCryptoTest {

    private val senderPrivate = "yfWPiYE-n46HLnH0KqZOF1fJJU3MYrct3AELtAQ-oRw"
    private val senderPublic = "BP4z9KsN6nGRTbVYI_c7VJSPQTBtkgcy27mlmlMoZIIgDll6e3vCYLocInmYWAmS6TlzAC8wEqKK6PBru3jl7A8"
    private val receiverPublic = "BCVxsr7N_eNgVRqvHtD0zTZsEc6-VV-JvLexhqUzORcxaOzi6-AYWXvTBHm4bjyPjs7Vd8pZGH6SRpkNtoIAiw4"
    private val authSecret = "BTBZMqHH6r4Tts7J_aSIgg"
    private val salt = "DGv6ra1nlYgDCS1FRnbzlw"

    private val expected = "DGv6ra1nlYgDCS1FRnbzlwAAEABBBP4z9KsN6nGRTbVYI_c7VJSPQTBtkgcy27mlmlMoZIIgDll6e3vCYLocInmYWAmS6TlzAC8wEqKK6PBru3jl7A_yl95bQpu6cVPTpK4Mqgkf1CXztLVBSt2Ks3oZwbuwXPXLWyouBWLVWGNWQexSgSxsj_Qulcy4a-fN"

    @Test
    fun `encrypts the example of RFC 8291`() {
        val sender = KeyPair(
            WebPushCrypto.publicKeyOf(WebPushCrypto.unbase64(senderPublic)),
            WebPushCrypto.privateKeyOf(WebPushCrypto.unbase64(senderPrivate)),
        )
        val body = WebPushCrypto.encrypt(
            "When I grow up, I want to be a watermelon".toByteArray(),
            WebPushCrypto.unbase64(receiverPublic),
            WebPushCrypto.unbase64(authSecret),
            sender,
            WebPushCrypto.unbase64(salt),
        )
        assertEquals(expected, WebPushCrypto.base64(body))
    }

    @Test
    fun `a generated key survives the trip through its point and scalar`() {
        val pair = WebPushCrypto.generateKeyPair()
        val point = WebPushCrypto.pointOf(pair.public as ECPublicKey)
        assertEquals(65, point.size)
        assertEquals(pair.public, WebPushCrypto.publicKeyOf(point))
        val scalar = WebPushCrypto.privateScalarOf(pair.private as java.security.interfaces.ECPrivateKey)
        assertEquals(pair.private, WebPushCrypto.privateKeyOf(scalar))
    }

    @Test
    fun `the VAPID token is a JWT signed with the key`() {
        val pair = WebPushCrypto.generateKeyPair()
        val token = WebPushCrypto.vapidToken("https://push.example", "https://site.example", 2_000_000_000, pair.private as java.security.interfaces.ECPrivateKey)
        val (header, claims, signature) = token.split('.')
        assertEquals("""{"typ":"JWT","alg":"ES256"}""", String(WebPushCrypto.unbase64(header)))
        assertEquals("""{"aud":"https://push.example","exp":2000000000,"sub":"https://site.example"}""", String(WebPushCrypto.unbase64(claims)))
        val verifier = Signature.getInstance("SHA256withECDSAinP1363Format").apply {
            initVerify(pair.public)
            update("$header.$claims".toByteArray())
        }
        assertTrue(verifier.verify(WebPushCrypto.unbase64(signature)))
    }
}
