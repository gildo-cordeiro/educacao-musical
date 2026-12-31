package br.com.escolamusica.api.recovery.dto

import jakarta.validation.constraints.Email
import jakarta.validation.constraints.NotBlank
import jakarta.validation.constraints.Size

data class PasswordResetRequest(
    @field:NotBlank(message = "Informe o e-mail ou o celular.")
    @field:Size(max = 254, message = "Confira o e-mail ou o celular.")
    val login: String = "",
)

data class PasswordResetConfirmRequest(
    @field:NotBlank(message = "O link está incompleto. Peça um novo em \"Esqueci a senha\".")
    @field:Size(max = 200, message = "O link está incompleto. Peça um novo em \"Esqueci a senha\".")
    val token: String = "",
    @field:NotBlank(message = "Use pelo menos 6 caracteres.")
    @field:Size(min = 6, message = "Use pelo menos 6 caracteres.")
    @field:Size(max = 72, message = "Use no máximo 72 caracteres.")
    val password: String = "",
)

data class ConfirmLinkRequest(
    @field:NotBlank(message = "O link está incompleto. Peça um novo.")
    @field:Size(max = 200, message = "O link está incompleto. Peça um novo.")
    val token: String = "",
)

data class ProfileEmailResponse(val email: String?, val confirmed: Boolean, val viaPhone: Boolean)

data class ChangePhoneRequest(
    @field:NotBlank(message = "Informe o novo celular.")
    @field:Size(max = 30, message = "Confira o celular.")
    val phone: String = "",
    @field:NotBlank(message = "Informe a sua senha atual.")
    val currentPassword: String = "",
)

data class ChangeEmailRequest(
    @field:NotBlank(message = "Informe o novo e-mail.")
    @field:Email(message = "Confira o e-mail: parece que falta alguma coisa.")
    @field:Size(max = 254, message = "Esse e-mail é grande demais.")
    val email: String = "",
    @field:NotBlank(message = "Informe a sua senha atual.")
    val currentPassword: String = "",
)
