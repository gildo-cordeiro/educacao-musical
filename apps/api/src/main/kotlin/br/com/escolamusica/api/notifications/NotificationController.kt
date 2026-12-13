package br.com.escolamusica.api.notifications

import br.com.escolamusica.api.notifications.dto.PublicKeyResponse
import br.com.escolamusica.api.notifications.dto.SubscriptionRequest
import br.com.escolamusica.api.shared.security.UserToken
import jakarta.validation.Valid
import org.springframework.http.HttpStatus
import org.springframework.web.bind.annotation.DeleteMapping
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PutMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.RequestParam
import org.springframework.web.bind.annotation.ResponseStatus
import org.springframework.web.bind.annotation.RestController

@RestController
class NotificationController(private val notifications: NotificationService) {

    @GetMapping("/push/public-key")
    fun publicKey(@Suppress("UNUSED_PARAMETER") token: UserToken): PublicKeyResponse = PublicKeyResponse(notifications.publicKey())

    @PutMapping("/push/subscription")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    fun subscribe(token: UserToken, @Valid @RequestBody request: SubscriptionRequest) {
        notifications.subscribe(token, request.endpoint, request.p256dh, request.auth)
    }

    @DeleteMapping("/push/subscription")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    fun unsubscribe(token: UserToken, @RequestParam endpoint: String) {
        notifications.unsubscribe(token, endpoint)
    }
}
