package br.com.escolamusica.api.profiles

import br.com.escolamusica.api.shared.database.ServiceDatabase
import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.security.Caller
import br.com.escolamusica.api.shared.security.Role
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.NotFoundException
import org.springframework.stereotype.Service

@Service
class ProfileService(
    private val db: UserDatabase,
    private val service: ServiceDatabase,
    private val repository: ProfileRepository,
) {
    fun ofCaller(token: UserToken): Profile = db.asUser(token) { sql ->
        val row = repository.findCaller(sql) ?: throw NotFoundException("Seu login não tem um perfil no app.")
        val activeRole = Caller.activeRole(row.roles, token.requestedRole)
        val permissions = if (activeRole != null && row.school != null) sql.permissions.granted() else emptyList()
        val teacherId = if (activeRole == Role.TEACHER && row.school != null) repository.teacherIdOf(sql) else null
        Profile(row.id, row.name, row.roles, activeRole, row.school, permissions, teacherId)
    }

    fun rename(token: UserToken, name: String): Profile {
        ofCaller(token)
        service.run { sql -> repository.rename(sql, token.userId, name) }
        return ofCaller(token)
    }
}
