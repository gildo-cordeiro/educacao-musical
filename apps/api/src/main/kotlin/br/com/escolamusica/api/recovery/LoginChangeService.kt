package br.com.escolamusica.api.recovery

import br.com.escolamusica.api.recovery.dto.ProfileEmailResponse
import br.com.escolamusica.api.shared.database.ServiceDatabase
import br.com.escolamusica.api.shared.email.EmailSender
import br.com.escolamusica.api.shared.ratelimit.RateLimiter
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.supabase.AuthAdmin
import br.com.escolamusica.api.shared.supabase.AuthAdminException
import br.com.escolamusica.api.shared.web.ApiException
import br.com.escolamusica.api.shared.web.BadRequestException
import br.com.escolamusica.api.shared.web.ConflictException
import br.com.escolamusica.api.shared.web.ServiceUnavailableException
import br.com.escolamusica.api.shared.web.TooManyRequestsException
import org.slf4j.LoggerFactory
import org.springframework.stereotype.Service
import java.time.Duration

@Service
class LoginChangeService(
    private val service: ServiceDatabase,
    private val repository: RecoveryRepository,
    private val auth: AuthAdmin,
    private val sender: EmailSender,
    private val limiter: RateLimiter,
    private val properties: RecoveryProperties,
) {
    private val log = LoggerFactory.getLogger(LoginChangeService::class.java)

    fun emailOf(token: UserToken): ProfileEmailResponse = service.run { sql ->
        val login = repository.loginOf(sql, token.userId)
        if (PhoneLogin.isPhoneLogin(login)) {
            val row = repository.profileEmailOf(sql, token.userId)
            ProfileEmailResponse(row?.email, row?.confirmed ?: false, viaPhone = true)
        } else {
            ProfileEmailResponse(login, confirmed = true, viaPhone = false)
        }
    }

    fun changePhone(token: UserToken, phone: String, currentPassword: String) {
        limiter.check("login-change", token.userId.toString(), CHANGE_LIMIT, Duration.ofHours(1))
        val newLogin = PhoneLogin.emailOf(phone)?.takeIf { PhoneLogin.isPhoneLogin(it) }
            ?: throw BadRequestException("Informe o celular com DDD.")
        val login = service.run { repository.loginOf(it, token.userId) }
        if (login == null || !PhoneLogin.isPhoneLogin(login)) throw BadRequestException("O seu login é um e-mail, não um celular.")
        requirePassword(login, currentPassword)
        if (login == newLogin) return
        if (service.run { repository.userIdOf(it, newLogin) } != null) throw ConflictException("Esse celular já tem um login no app.")
        try {
            auth.updateEmail(token.userId, newLogin)
        } catch (e: AuthAdminException) {
            if (e.errorCode == EMAIL_EXISTS) throw ConflictException("Esse celular já tem um login no app.")
            throw e
        }
        service.run { repository.updateTeacherPhone(it, token.userId, PhoneLogin.formatted(newLogin)) }
    }

    fun requestEmailChange(token: UserToken, email: String, currentPassword: String) {
        if (!sender.configured) throw ServiceUnavailableException("O envio de e-mails ainda não está ligado. Avise o administrador da escola.")
        limiter.check("login-change", token.userId.toString(), CHANGE_LIMIT, Duration.ofHours(1))
        val login = service.run { repository.loginOf(it, token.userId) } ?: throw BadRequestException("Não achamos o seu login.")
        requirePassword(login, currentPassword)
        val viaPhone = PhoneLogin.isPhoneLogin(login)
        val purpose = if (viaPhone) TokenPurpose.CONFIRM_EMAIL else TokenPurpose.CHANGE_EMAIL
        val pending = service.run { sql ->
            if (!viaPhone && login == email) return@run null
            if (!viaPhone && repository.userIdOf(sql, email) != null) throw ConflictException("Esse e-mail já tem um login no app.")
            val current = repository.profileEmailOf(sql, token.userId)
            if (viaPhone && current != null && current.email == email && current.confirmed) return@run null
            if (repository.issuedWithin(sql, token.userId, purpose, COOLDOWN_SECONDS)) {
                throw TooManyRequestsException("Espere 1 minuto para pedir de novo.")
            }
            val link = RecoveryTokens.generate()
            if (viaPhone) repository.saveProfileEmail(sql, token.userId, email)
            repository.deleteUnused(sql, token.userId, purpose)
            repository.insertToken(sql, token.userId, purpose, email, RecoveryTokens.hash(link), CONFIRM_SECONDS)
            val name = repository.nameOf(sql, token.userId)
            val url = "${properties.site}/confirmar-email?token=$link"
            if (viaPhone) RecoveryMessages.confirm(email, name, url) else RecoveryMessages.changeEmail(email, name, url)
        } ?: return
        try {
            sender.send(pending)
        } catch (e: RuntimeException) {
            log.error("Could not send the e-mail confirmation: {}", e::class.simpleName)
            throw ServiceUnavailableException("Não foi possível enviar o e-mail agora. Tente de novo em instantes.")
        }
    }

    fun confirmEmail(token: String, ip: String) {
        limiter.check("confirm-email", ip, CONFIRM_LIMIT, Duration.ofMinutes(15))
        val hash = RecoveryTokens.hash(token.trim())
        val changed = service.run { repository.consume(it, hash, TokenPurpose.CHANGE_EMAIL) }
        if (changed != null) {
            try {
                applyLoginChange(changed)
            } catch (e: ApiException) {
                throw e
            } catch (e: RuntimeException) {
                service.run { repository.restore(it, hash) }
                throw e
            }
            return
        }
        service.run { sql ->
            val consumed = repository.consume(sql, hash, TokenPurpose.CONFIRM_EMAIL) ?: throw BadRequestException(INVALID_LINK)
            if (!repository.confirmProfileEmail(sql, consumed.userId, consumed.email)) throw BadRequestException(INVALID_LINK)
        }
    }

    private fun applyLoginChange(consumed: ConsumedToken) {
        if (service.run { repository.userIdOf(it, consumed.email) } != null) throw ConflictException("Esse e-mail já tem um login no app.")
        try {
            auth.updateEmail(consumed.userId, consumed.email)
        } catch (e: AuthAdminException) {
            if (e.errorCode == EMAIL_EXISTS) throw ConflictException("Esse e-mail já tem um login no app.")
            throw e
        }
    }

    private fun requirePassword(login: String, password: String) {
        if (!auth.passwordMatches(login, password)) throw BadRequestException("A senha atual não confere.")
    }

    private companion object {
        const val CHANGE_LIMIT = 10
        const val CONFIRM_LIMIT = 10
        const val COOLDOWN_SECONDS = 60
        const val CONFIRM_SECONDS = RecoveryMessages.CONFIRM_HOURS * 3600
        const val EMAIL_EXISTS = "email_exists"
        const val INVALID_LINK = "Este link venceu ou já foi usado. Peça um novo."
    }
}
