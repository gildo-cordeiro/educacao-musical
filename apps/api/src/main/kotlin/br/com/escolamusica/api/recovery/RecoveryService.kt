package br.com.escolamusica.api.recovery

import br.com.escolamusica.api.shared.database.ServiceDatabase
import br.com.escolamusica.api.shared.database.ServiceSql
import br.com.escolamusica.api.shared.email.EmailSender
import br.com.escolamusica.api.shared.ratelimit.RateLimiter
import br.com.escolamusica.api.shared.supabase.AuthAdmin
import br.com.escolamusica.api.shared.supabase.AuthAdminException
import br.com.escolamusica.api.shared.web.BadRequestException
import org.slf4j.LoggerFactory
import org.springframework.stereotype.Service
import java.time.Duration
import java.util.UUID

@Service
class RecoveryService(
    private val service: ServiceDatabase,
    private val repository: RecoveryRepository,
    private val auth: AuthAdmin,
    private val sender: EmailSender,
    private val limiter: RateLimiter,
    private val properties: RecoveryProperties,
) {
    private val log = LoggerFactory.getLogger(RecoveryService::class.java)

    fun requestReset(login: String, ip: String) {
        limiter.check("reset-request", ip, IP_LIMIT, Duration.ofHours(1))
        val loginEmail = PhoneLogin.emailOf(login) ?: throw BadRequestException("Informe um e-mail ou um celular com DDD.")
        limiter.check("reset-login", loginEmail, LOGIN_LIMIT, Duration.ofHours(1))
        val started = System.nanoTime()
        try {
            deliverReset(loginEmail)
        } finally {
            waitForMinimumResponse(started)
        }
    }

    private fun deliverReset(loginEmail: String) {
        val pending = service.run { sql ->
            val userId = repository.confirmedUserIdOf(sql, loginEmail) ?: return@run null
            val destination = destinationOf(sql, userId, loginEmail) ?: return@run null
            if (repository.issuedWithin(sql, userId, TokenPurpose.RESET, COOLDOWN_SECONDS)) return@run null
            val token = RecoveryTokens.generate()
            repository.deleteUnused(sql, userId, TokenPurpose.RESET)
            repository.insertToken(sql, userId, TokenPurpose.RESET, destination, RecoveryTokens.hash(token), RESET_SECONDS)
            RecoveryMessages.reset(destination, repository.nameOf(sql, userId), "${properties.site}/redefinir-senha?token=$token")
        } ?: return
        try {
            sender.send(pending)
        } catch (e: RuntimeException) {
            log.error("Could not send the password reset e-mail: {}", e::class.simpleName)
        }
    }

    private fun waitForMinimumResponse(startedNanos: Long) {
        val remaining = properties.minimumResponseMillis - (System.nanoTime() - startedNanos) / NANOS_PER_MILLI
        if (remaining <= 0) return
        try {
            Thread.sleep(remaining)
        } catch (e: InterruptedException) {
            Thread.currentThread().interrupt()
        }
    }

    fun confirmReset(token: String, password: String, ip: String) {
        limiter.check("reset-confirm", ip, CONFIRM_LIMIT, Duration.ofMinutes(15))
        val hash = RecoveryTokens.hash(token.trim())
        val consumed = service.run { repository.consume(it, hash, TokenPurpose.RESET) } ?: throw BadRequestException(INVALID_LINK)
        try {
            val user = auth.getUser(consumed.userId) ?: throw BadRequestException(INVALID_LINK)
            auth.updatePassword(consumed.userId, password, user.metadata + ("needs_password" to false))
        } catch (e: AuthAdminException) {
            service.run { repository.restore(it, hash) }
            throw refusal(e)
        } catch (e: RuntimeException) {
            service.run { repository.restore(it, hash) }
            throw e
        }
        runCatching {
            service.run {
                repository.revokeSessions(it, consumed.userId)
                repository.deleteUnused(it, consumed.userId, TokenPurpose.RESET)
            }
        }.onFailure { log.error("Could not end the sessions after a password reset", it) }
    }

    private fun destinationOf(sql: ServiceSql, userId: UUID, loginEmail: String): String? =
        if (PhoneLogin.isPhoneLogin(loginEmail)) repository.profileEmailOf(sql, userId)?.takeIf { it.confirmed }?.email else loginEmail

    private fun refusal(e: AuthAdminException): RuntimeException = when (e.errorCode) {
        "same_password" -> BadRequestException("A senha nova precisa ser diferente da atual.")
        "weak_password" -> BadRequestException("Essa senha é fraca demais. Escolha uma senha maior ou menos comum.")
        else -> e
    }

    private companion object {
        const val IP_LIMIT = 10
        const val LOGIN_LIMIT = 5
        const val NANOS_PER_MILLI = 1_000_000L
        const val CONFIRM_LIMIT = 10
        const val COOLDOWN_SECONDS = 60
        const val RESET_SECONDS = RecoveryMessages.RESET_MINUTES * 60
        const val INVALID_LINK = "Este link venceu ou já foi usado. Peça um novo."
    }
}
