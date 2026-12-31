package br.com.escolamusica.api.permissions

import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.security.Permission
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.BadRequestException
import org.springframework.stereotype.Service

@Service
class PermissionService(private val db: UserDatabase, private val repository: PermissionRepository) {

    fun ofTeachers(token: UserToken): List<TeacherPermission> = db.asUser(token) { sql ->
        val caller = sql.caller
        caller.requireOwner()
        list(repository.overrides(sql, caller.schoolId))
    }

    fun set(token: UserToken, key: String, enabled: Boolean): List<TeacherPermission> = db.asUser(token) { sql ->
        val caller = sql.caller
        caller.requireOwner()
        val permission = Permission.parse(key) ?: throw BadRequestException("Permissão desconhecida.")
        if (!permission.available) throw BadRequestException("Essa permissão ainda não está disponível.")
        repository.save(sql, caller.schoolId, permission, enabled)
        list(repository.overrides(sql, caller.schoolId))
    }

    private fun list(overrides: Map<Permission, Boolean>) =
        Permission.entries.map { TeacherPermission(it, overrides[it] ?: it.defaultForTeacher) }
}
