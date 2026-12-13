package br.com.escolamusica.api.notifications.webpush

import org.slf4j.LoggerFactory
import org.springframework.beans.factory.annotation.Value
import org.springframework.http.client.JdkClientHttpRequestFactory
import org.springframework.stereotype.Component
import org.springframework.web.client.RestClient
import java.net.URI
import java.net.http.HttpClient
import java.time.Clock
import java.time.Duration

data class PushTarget(val id: Long, val endpoint: String, val p256dh: String, val auth: String)

enum class PushResult { SENT, GONE, FAILED }

interface PushGateway {
    fun send(target: PushTarget, payload: ByteArray, keys: VapidKeys): PushResult
}

@Component
class WebPushGateway(private val clock: Clock, @Value("\${push.contact}") private val contact: String) : PushGateway {

    private val log = LoggerFactory.getLogger(WebPushGateway::class.java)

    private val client: RestClient by lazy {
        val http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build()
        RestClient.builder().requestFactory(JdkClientHttpRequestFactory(http).apply { setReadTimeout(Duration.ofSeconds(10)) }).build()
    }

    override fun send(target: PushTarget, payload: ByteArray, keys: VapidKeys): PushResult {
        val body = try {
            WebPushCrypto.encrypt(payload, WebPushCrypto.unbase64(target.p256dh), WebPushCrypto.unbase64(target.auth))
        } catch (e: IllegalArgumentException) {
            log.error("Subscription {} has unusable keys", target.id, e)
            return PushResult.FAILED
        }
        val uri = URI.create(target.endpoint)
        val audience = "${uri.scheme}://${uri.authority}"
        val expires = clock.instant().plus(TOKEN_LIFETIME).epochSecond
        val token = WebPushCrypto.vapidToken(audience, contact, expires, keys.privateKey)
        val status = try {
            client.post().uri(uri)
                .header("Authorization", "vapid t=$token, k=${keys.publicKey}")
                .header("Content-Encoding", "aes128gcm")
                .header("TTL", MESSAGE_TTL_SECONDS.toString())
                .header("Content-Type", "application/octet-stream")
                .body(body)
                .exchange { _, response -> response.statusCode.value() }
        } catch (e: RuntimeException) {
            log.error("Push to subscription {} failed", target.id, e)
            return PushResult.FAILED
        } ?: return PushResult.FAILED
        return when {
            status in 200..299 -> PushResult.SENT
            status == 404 || status == 410 -> PushResult.GONE
            else -> {
                log.error("Push to subscription {} answered {}", target.id, status)
                PushResult.FAILED
            }
        }
    }

    private companion object {
        val TOKEN_LIFETIME: Duration = Duration.ofHours(12)
        const val MESSAGE_TTL_SECONDS = 12 * 60 * 60
    }
}
