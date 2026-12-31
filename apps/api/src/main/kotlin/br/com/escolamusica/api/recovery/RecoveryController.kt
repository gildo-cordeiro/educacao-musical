package br.com.escolamusica.api.recovery

import br.com.escolamusica.api.recovery.dto.ChangeEmailRequest
import br.com.escolamusica.api.recovery.dto.ChangePhoneRequest
import br.com.escolamusica.api.recovery.dto.ConfirmLinkRequest
import br.com.escolamusica.api.recovery.dto.PasswordResetConfirmRequest
import br.com.escolamusica.api.recovery.dto.PasswordResetRequest
import br.com.escolamusica.api.recovery.dto.ProfileEmailResponse
import br.com.escolamusica.api.shared.ratelimit.clientIp
import br.com.escolamusica.api.shared.security.UserToken
import jakarta.servlet.http.HttpServletRequest
import jakarta.validation.Valid
import org.springframework.http.HttpStatus
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PostMapping
import org.springframework.web.bind.annotation.PutMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.ResponseStatus
import org.springframework.web.bind.annotation.RestController

@RestController
class RecoveryController(private val recovery: RecoveryService, private val changes: LoginChangeService) {

    @PostMapping("/password-reset/request")
    @ResponseStatus(HttpStatus.ACCEPTED)
    fun requestReset(@Valid @RequestBody request: PasswordResetRequest, http: HttpServletRequest) {
        recovery.requestReset(request.login, http.clientIp())
    }

    @PostMapping("/password-reset/confirm")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    fun confirmReset(@Valid @RequestBody request: PasswordResetConfirmRequest, http: HttpServletRequest) {
        recovery.confirmReset(request.token, request.password, http.clientIp())
    }

    @GetMapping("/profile/email")
    fun email(token: UserToken): ProfileEmailResponse = changes.emailOf(token)

    @PutMapping("/profile/phone")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    fun changePhone(token: UserToken, @Valid @RequestBody request: ChangePhoneRequest) {
        changes.changePhone(token, request.phone, request.currentPassword)
    }

    @PutMapping("/profile/email")
    @ResponseStatus(HttpStatus.ACCEPTED)
    fun changeEmail(token: UserToken, @Valid @RequestBody request: ChangeEmailRequest) {
        changes.requestEmailChange(token, request.email.trim().lowercase(), request.currentPassword)
    }

    @PostMapping("/profile/email/confirm")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    fun confirmEmail(@Valid @RequestBody request: ConfirmLinkRequest, http: HttpServletRequest) {
        changes.confirmEmail(request.token, http.clientIp())
    }
}
