package br.com.escolamusica.api.notifications.webpush

import java.math.BigInteger
import java.nio.ByteBuffer
import java.security.AlgorithmParameters
import java.security.KeyFactory
import java.security.KeyPair
import java.security.KeyPairGenerator
import java.security.SecureRandom
import java.security.Signature
import java.security.interfaces.ECPrivateKey
import java.security.interfaces.ECPublicKey
import java.security.spec.ECGenParameterSpec
import java.security.spec.ECParameterSpec
import java.security.spec.ECPrivateKeySpec
import java.security.spec.ECPoint
import java.security.spec.ECPublicKeySpec
import java.util.Base64
import javax.crypto.Cipher
import javax.crypto.KeyAgreement
import javax.crypto.Mac
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

object WebPushCrypto {

    private const val CURVE = "secp256r1"
    private const val RECORD_SIZE = 4096
    private const val POINT_SIZE = 65
    private val random = SecureRandom()
    private val encoder = Base64.getUrlEncoder().withoutPadding()
    private val decoder = Base64.getUrlDecoder()

    private val curve: ECParameterSpec by lazy {
        AlgorithmParameters.getInstance("EC").apply { init(ECGenParameterSpec(CURVE)) }.getParameterSpec(ECParameterSpec::class.java)
    }

    fun base64(bytes: ByteArray): String = encoder.encodeToString(bytes)

    fun unbase64(text: String): ByteArray = decoder.decode(text)

    fun generateKeyPair(): KeyPair = KeyPairGenerator.getInstance("EC").apply { initialize(ECGenParameterSpec(CURVE)) }.generateKeyPair()

    fun pointOf(key: ECPublicKey): ByteArray =
        byteArrayOf(4) + unsigned(key.w.affineX, 32) + unsigned(key.w.affineY, 32)

    fun publicKeyOf(point: ByteArray): ECPublicKey {
        require(point.size == POINT_SIZE && point[0] == 4.toByte()) { "not an uncompressed P-256 point" }
        val x = BigInteger(1, point.copyOfRange(1, 33))
        val y = BigInteger(1, point.copyOfRange(33, 65))
        return KeyFactory.getInstance("EC").generatePublic(ECPublicKeySpec(ECPoint(x, y), curve)) as ECPublicKey
    }

    fun publicKeyOf(x: ByteArray, y: ByteArray): ECPublicKey = publicKeyOf(byteArrayOf(4) + x + y)

    fun privateKeyOf(d: ByteArray): ECPrivateKey =
        KeyFactory.getInstance("EC").generatePrivate(ECPrivateKeySpec(BigInteger(1, d), curve)) as ECPrivateKey

    fun privateScalarOf(key: ECPrivateKey): ByteArray = unsigned(key.s, 32)

    fun encrypt(
        payload: ByteArray,
        receiverPublic: ByteArray,
        authSecret: ByteArray,
        sender: KeyPair = generateKeyPair(),
        salt: ByteArray = ByteArray(16).also(random::nextBytes),
    ): ByteArray {
        val senderPoint = pointOf(sender.public as ECPublicKey)
        val agreement = KeyAgreement.getInstance("ECDH").apply {
            init(sender.private)
            doPhase(publicKeyOf(receiverPublic), true)
        }
        val shared = agreement.generateSecret()

        val keyMaterial = expand(hmac(authSecret, shared), "WebPush: info\u0000".toByteArray() + receiverPublic + senderPoint, 32)
        val prk = hmac(salt, keyMaterial)
        val key = expand(prk, "Content-Encoding: aes128gcm\u0000".toByteArray(), 16)
        val nonce = expand(prk, "Content-Encoding: nonce\u0000".toByteArray(), 12)

        val cipher = Cipher.getInstance("AES/GCM/NoPadding").apply {
            init(Cipher.ENCRYPT_MODE, SecretKeySpec(key, "AES"), GCMParameterSpec(128, nonce))
        }
        val encrypted = cipher.doFinal(payload + byteArrayOf(2))
        require(encrypted.size <= RECORD_SIZE) { "payload too large for one record" }

        return ByteBuffer.allocate(16 + 4 + 1 + senderPoint.size + encrypted.size)
            .put(salt).putInt(RECORD_SIZE).put(senderPoint.size.toByte()).put(senderPoint).put(encrypted)
            .array()
    }

    fun vapidToken(audience: String, subject: String, expiresAtSeconds: Long, privateKey: ECPrivateKey): String {
        val header = base64("""{"typ":"JWT","alg":"ES256"}""".toByteArray())
        val claims = base64("""{"aud":"$audience","exp":$expiresAtSeconds,"sub":"$subject"}""".toByteArray())
        val signature = Signature.getInstance("SHA256withECDSAinP1363Format").apply {
            initSign(privateKey)
            update("$header.$claims".toByteArray())
        }.sign()
        return "$header.$claims.${base64(signature)}"
    }

    private fun hmac(key: ByteArray, data: ByteArray): ByteArray =
        Mac.getInstance("HmacSHA256").apply { init(SecretKeySpec(key, "HmacSHA256")) }.doFinal(data)

    private fun expand(prk: ByteArray, info: ByteArray, length: Int): ByteArray =
        hmac(prk, info + byteArrayOf(1)).copyOf(length)

    private fun unsigned(value: BigInteger, size: Int): ByteArray {
        val bytes = value.toByteArray().let { if (it.size > size) it.copyOfRange(it.size - size, it.size) else it }
        return ByteArray(size - bytes.size) + bytes
    }
}
