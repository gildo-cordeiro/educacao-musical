package br.com.escolamusica.api.teachers.dto

import br.com.escolamusica.api.teachers.TeacherInvite
import jakarta.validation.constraints.Pattern

class TeacherInviteRequest(
    email: String = "",
    val reset: Boolean = false,
) {
    @field:Pattern(regexp = "^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", message = "Informe o celular com DDD.")
    val email: String = email.trim().lowercase()
}

data class TeacherInviteResponse(val code: String?, val phoneChanged: Boolean)

fun TeacherInvite.toResponse() = TeacherInviteResponse(code, phoneChanged)
