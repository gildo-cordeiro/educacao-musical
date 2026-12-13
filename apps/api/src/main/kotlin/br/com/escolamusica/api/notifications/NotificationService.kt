package br.com.escolamusica.api.notifications

import br.com.escolamusica.api.notifications.webpush.VapidKeys
import br.com.escolamusica.api.shared.database.ServiceDatabase
import br.com.escolamusica.api.shared.security.UserToken
import com.fasterxml.jackson.databind.ObjectMapper
import org.springframework.stereotype.Service

@Service
class NotificationService(
    private val service: ServiceDatabase,
    private val repository: NotificationRepository,
    private val mapper: ObjectMapper,
) {
    fun keys(): VapidKeys = service.run { sql ->
        val stored = repository.findKeys(sql) ?: run {
            val created = VapidKeys.generate(mapper)
            repository.insertKeys(sql, StoredVapidKeys(created.publicKey, created.publicJwk, created.privateJwk))
            repository.findKeys(sql) ?: error("push_keys is empty right after an insert")
        }
        VapidKeys.fromStored(mapper, stored.publicKey, stored.publicJwk, stored.privateJwk)
    }

    fun publicKey(): String = keys().publicKey

    fun subscribe(token: UserToken, endpoint: String, p256dh: String, auth: String) {
        service.run { sql -> repository.saveSubscription(sql, token.userId, endpoint, p256dh, auth) }
    }

    fun unsubscribe(token: UserToken, endpoint: String) {
        service.run { sql -> repository.deleteSubscription(sql, token.userId, endpoint) }
    }
}
