package br.com.escolamusica.api.profiles.dto

import br.com.escolamusica.api.profiles.Profile
import java.util.UUID

data class ProfileResponse(
    val id: UUID,
    val name: String,
    val role: String?,
    val roles: List<String>,
    val schoolId: Long?,
    val schoolName: String?,
    val accentColor: String?,
)

fun Profile.toResponse() = ProfileResponse(
    id = id,
    name = name,
    role = activeRole?.value,
    roles = roles.sortedBy { it.ordinal }.map { it.value },
    schoolId = school?.id,
    schoolName = school?.name,
    accentColor = school?.accentColor,
)
