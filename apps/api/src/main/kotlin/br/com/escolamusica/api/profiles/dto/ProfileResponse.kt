package br.com.escolamusica.api.profiles.dto

import br.com.escolamusica.api.profiles.Profile
import java.util.UUID

data class ProfileResponse(val id: UUID, val name: String, val role: String, val schoolId: Long?, val schoolName: String?)

fun Profile.toResponse() = ProfileResponse(id, name, role.value, school?.id, school?.name)
