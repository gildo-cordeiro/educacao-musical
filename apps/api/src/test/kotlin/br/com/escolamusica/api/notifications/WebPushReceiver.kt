package br.com.escolamusica.api.notifications

import br.com.escolamusica.api.notifications.webpush.WebPushCrypto
import com.sun.net.httpserver.HttpServer
import java.net.InetSocketAddress
import java.security.KeyPair
import java.security.SecureRandom
import java.security.interfaces.ECPrivateKey
import java.security.interfaces.ECPublicKey
import java.util.concurrent.CopyOnWriteArrayList
import javax.crypto.Cipher
import javax.crypto.KeyAgreement
import javax.crypto.Mac
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

class WebPushReceiver {

    class Received(val path: String, val authorization: String?, val encoding: String?, val body: ByteArray)

    val requests = CopyOnWriteArrayList<Received>()
    val browser: KeyPair = WebPushCrypto.generateKeyPair()
    val authSecret = ByteArray(16).also(SecureRandom()::nextBytes)

    private val server = HttpServer.create(InetSocketAddress("localhost", 0), 0).apply {
        createContext("/") { exchange ->
            requests += Received(
                exchange.requestURI.path,
                exchange.requestHeaders.getFirst("Authorization"),
                exchange.requestHeaders.getFirst("Content-Encoding"),
                exchange.requestBody.readAllBytes(),
            )
            val status = when {
                exchange.requestURI.path.startsWith("/gone") -> 410
                exchange.requestURI.path.startsWith("/broken") -> 500
                else -> 201
            }
            exchange.sendResponseHeaders(status, -1)
            exchange.close()
        }
        start()
    }

    val p256dh: String = WebPushCrypto.base64(WebPushCrypto.pointOf(browser.public as ECPublicKey))
    val auth: String = WebPushCrypto.base64(authSecret)

    fun stop() = server.stop(0)

    fun endpoint(path: String) = "http://localhost:${server.address.port}$path"

    fun text(request: Received): String {
        val body = request.body
        val salt = body.copyOfRange(0, 16)
        val idLength = body[20].toInt()
        val senderPoint = body.copyOfRange(21, 21 + idLength)
        val encrypted = body.copyOfRange(21 + idLength, body.size)
        val receiverPoint = WebPushCrypto.pointOf(browser.public as ECPublicKey)
        val shared = KeyAgreement.getInstance("ECDH").apply {
            init(browser.private as ECPrivateKey)
            doPhase(WebPushCrypto.publicKeyOf(senderPoint), true)
        }.generateSecret()
        val keyMaterial = hmac(hmac(authSecret, shared), "WebPush: info\u0000".toByteArray() + receiverPoint + senderPoint + byteArrayOf(1)).copyOf(32)
        val prk = hmac(salt, keyMaterial)
        val key = hmac(prk, "Content-Encoding: aes128gcm\u0000".toByteArray() + byteArrayOf(1)).copyOf(16)
        val nonce = hmac(prk, "Content-Encoding: nonce\u0000".toByteArray() + byteArrayOf(1)).copyOf(12)
        val plain = Cipher.getInstance("AES/GCM/NoPadding").apply {
            init(Cipher.DECRYPT_MODE, SecretKeySpec(key, "AES"), GCMParameterSpec(128, nonce))
        }.doFinal(encrypted)
        check(plain.last() == 2.toByte()) { "missing padding delimiter" }
        return String(plain, 0, plain.size - 1)
    }

    private fun hmac(key: ByteArray, data: ByteArray): ByteArray =
        Mac.getInstance("HmacSHA256").apply { init(SecretKeySpec(key, "HmacSHA256")) }.doFinal(data)
}
