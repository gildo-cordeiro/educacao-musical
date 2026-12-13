package br.com.escolamusica.api.notifications.webpush

import com.fasterxml.jackson.databind.ObjectMapper
import java.security.interfaces.ECPrivateKey

class VapidKeys(val publicKey: String, val privateKey: ECPrivateKey, val publicJwk: String, val privateJwk: String) {

    override fun toString() = "VapidKeys(publicKey=$publicKey)"

    companion object {
        fun generate(mapper: ObjectMapper): VapidKeys {
            val pair = WebPushCrypto.generateKeyPair()
            val point = WebPushCrypto.pointOf(pair.public as java.security.interfaces.ECPublicKey)
            val x = WebPushCrypto.base64(point.copyOfRange(1, 33))
            val y = WebPushCrypto.base64(point.copyOfRange(33, 65))
            val d = WebPushCrypto.base64(WebPushCrypto.privateScalarOf(pair.private as ECPrivateKey))
            return VapidKeys(
                publicKey = WebPushCrypto.base64(point),
                privateKey = pair.private as ECPrivateKey,
                publicJwk = mapper.writeValueAsString(mapOf("kty" to "EC", "crv" to "P-256", "x" to x, "y" to y)),
                privateJwk = mapper.writeValueAsString(mapOf("kty" to "EC", "crv" to "P-256", "x" to x, "y" to y, "d" to d)),
            )
        }

        fun fromStored(mapper: ObjectMapper, publicKey: String, publicJwk: String, privateJwk: String): VapidKeys {
            val d = mapper.readTree(privateJwk).path("d").asText()
            return VapidKeys(publicKey, WebPushCrypto.privateKeyOf(WebPushCrypto.unbase64(d)), publicJwk, privateJwk)
        }
    }
}
