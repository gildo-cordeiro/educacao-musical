package br.com.escolamusica.api.notifications.dto

import jakarta.validation.constraints.NotBlank
import jakarta.validation.constraints.Pattern

class SubscriptionRequest(
    endpoint: String = "",
    p256dh: String = "",
    auth: String = "",
) {
    @field:Pattern(regexp = "^https://.+", message = "Este navegador não enviou os dados das notificações.")
    val endpoint: String = endpoint.trim()

    @field:NotBlank(message = "Este navegador não enviou os dados das notificações.")
    val p256dh: String = p256dh.trim()

    @field:NotBlank(message = "Este navegador não enviou os dados das notificações.")
    val auth: String = auth.trim()
}

data class PublicKeyResponse(val publicKey: String)

data class DailySummaryResponse(val sent: Int, val removed: Int)
