package br.com.escolamusica.api.profiles.dto

import br.com.escolamusica.api.profiles.Profile
import jakarta.validation.constraints.NotBlank
import jakarta.validation.constraints.Size
import java.util.UUID

data class ProfileResponse(
    val id: UUID,
    val name: String,
    val role: String?,
    val roles: List<String>,
    val schoolId: Long?,
    val schoolName: String?,
    val accentColor: String?,
    val permissions: List<String>,
    val teacherId: Long?,
)

fun Profile.toResponse() = ProfileResponse(
    id = id,
    name = name,
    role = activeRole?.value,
    roles = roles.sortedBy { it.ordinal }.map { it.value },
    schoolId = school?.id,
    schoolName = school?.name,
    accentColor = school?.accentColor,
    permissions = permissions.map { it.key },
    teacherId = teacherId,
)

data class RenameRequest(
    @field:NotBlank(message = "Informe seu nome.")
    @field:Size(max = 60, message = "Use no máximo 60 letras no nome.")
    val name: String = "",
)
