package br.com.escolamusica.api.shared.security

import br.com.escolamusica.api.shared.web.ForbiddenException
import java.util.UUID

data class Caller(val userId: UUID, val role: Role, val schoolId: Long?) {

    val isOwner: Boolean get() = role == Role.OWNER

    fun requireOwner() {
        if (!isOwner) throw ForbiddenException("Só o administrador da escola pode fazer isso.")
    }
}
