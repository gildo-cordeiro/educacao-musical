package br.com.escolamusica.api.shared.email

import br.com.escolamusica.api.shared.web.ServiceUnavailableException
import org.springframework.http.MediaType
import org.springframework.http.client.JdkClientHttpRequestFactory
import org.springframework.stereotype.Component
import org.springframework.web.client.RestClient
import java.net.http.HttpClient
import java.time.Duration

@Component
class BrevoEmailSender(private val brevo: BrevoProperties) : EmailSender {

    private val client: RestClient by lazy {
        val http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build()
        RestClient.builder()
            .baseUrl(brevo.baseUrl.trimEnd('/'))
            .requestFactory(JdkClientHttpRequestFactory(http).apply { setReadTimeout(Duration.ofSeconds(10)) })
            .build()
    }

    override val configured: Boolean get() = brevo.configured

    override fun send(message: EmailMessage) {
        if (!configured) throw ServiceUnavailableException("O envio de e-mails ainda não está ligado.")
        client.post()
            .uri("/v3/smtp/email")
            .header("api-key", brevo.apiKey)
            .contentType(MediaType.APPLICATION_JSON)
            .body(
                mapOf(
                    "sender" to mapOf("name" to brevo.senderName, "email" to brevo.senderEmail),
                    "to" to listOf(mapOf("email" to message.to)),
                    "subject" to message.subject,
                    "textContent" to message.text,
                ),
            )
            .retrieve()
            .toBodilessEntity()
    }
}
