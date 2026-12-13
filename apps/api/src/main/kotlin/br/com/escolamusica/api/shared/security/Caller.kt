package br.com.escolamusica.api.shared.security

import br.com.escolamusica.api.shared.web.BadRequestException
import br.com.escolamusica.api.shared.web.ForbiddenException
import java.util.UUID

data class Caller(val userId: UUID, val role: Role, val schoolId: Long) {

    val isOwner: Boolean get() = role == Role.OWNER

    fun requireOwner() {
        if (!isOwner) throw ForbiddenException("Só o administrador da escola pode fazer isso.")
    }

    companion object {
        const val NO_ROLE = "Seu login não tem um perfil ativo numa escola."
        const val ROLE_NOT_HELD = "Seu login não tem esse perfil nesta escola."
        const val CHOOSE_ROLE = "Escolha com qual perfil você quer entrar."

        fun activeRole(held: Set<Role>, requested: Role?): Role? =
            if (requested == null) held.singleOrNull() else requested.takeIf { it in held }

        fun resolve(userId: UUID, held: Set<Role>, schoolId: Long?, requested: Role?): Caller {
            if (held.isEmpty() || schoolId == null) throw ForbiddenException(NO_ROLE)
            if (requested != null && requested !in held) throw ForbiddenException(ROLE_NOT_HELD)
            val role = activeRole(held, requested) ?: throw BadRequestException(CHOOSE_ROLE)
            return Caller(userId, role, schoolId)
        }
    }
}
