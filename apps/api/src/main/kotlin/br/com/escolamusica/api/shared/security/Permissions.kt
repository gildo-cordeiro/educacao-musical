package br.com.escolamusica.api.shared.security

import br.com.escolamusica.api.shared.web.ForbiddenException

class Permissions(private val role: Role, private val overrides: Map<Permission, Boolean>) {

    fun has(permission: Permission): Boolean = when (role) {
        Role.OWNER -> true
        Role.TEACHER -> permission.available && (overrides[permission] ?: permission.defaultForTeacher)
    }

    fun require(permission: Permission) {
        if (!has(permission)) throw ForbiddenException(NOT_ALLOWED)
    }

    fun granted(): List<Permission> = Permission.entries.filter(::has)

    companion object {
        const val NOT_ALLOWED = "O administrador não liberou isso para o seu perfil."
    }
}
