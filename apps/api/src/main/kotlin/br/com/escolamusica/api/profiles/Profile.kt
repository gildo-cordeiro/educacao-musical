package br.com.escolamusica.api.profiles

import br.com.escolamusica.api.shared.security.Permission
import br.com.escolamusica.api.shared.security.Role
import java.util.UUID

data class Profile(val id: UUID, val name: String, val roles: Set<Role>, val activeRole: Role?, val school: School?, val permissions: List<Permission>, val teacherId: Long?)

data class School(val id: Long, val name: String, val accentColor: String?)
