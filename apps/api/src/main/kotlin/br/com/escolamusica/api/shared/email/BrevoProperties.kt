package br.com.escolamusica.api.shared.email

import org.springframework.boot.context.properties.ConfigurationProperties

@ConfigurationProperties("brevo")
data class BrevoProperties(
    val apiKey: String = "",
    val senderEmail: String = "",
    val senderName: String = "Educação Musical",
    val baseUrl: String = "https://api.brevo.com",
) {
    val configured: Boolean get() = apiKey.isNotBlank() && senderEmail.isNotBlank()
}
