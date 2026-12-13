package br.com.escolamusica.api.teachers

import br.com.escolamusica.api.shared.database.ServiceDatabase
import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.supabase.AuthAdmin
import br.com.escolamusica.api.shared.supabase.AuthAdminException
import br.com.escolamusica.api.shared.supabase.AuthUser
import br.com.escolamusica.api.shared.web.ConflictException
import br.com.escolamusica.api.shared.web.NotFoundException
import org.slf4j.LoggerFactory
import org.springframework.stereotype.Service
import java.util.UUID

@Service
class TeacherInviteService(
    private val db: UserDatabase,
    private val service: ServiceDatabase,
    private val repository: TeacherInviteRepository,
    private val auth: AuthAdmin,
) {
    private val log = LoggerFactory.getLogger(TeacherInviteService::class.java)

    fun invite(token: UserToken, teacherId: Long, email: String, reset: Boolean): TeacherInvite {
        val teacher = db.asUser(token) { sql ->
            val caller = sql.caller
            caller.requireOwner()
            repository.find(sql, caller.schoolId, teacherId) ?: throw NotFoundException("Professor não encontrado.")
        }
        if (service.run { repository.loginBelongsToOther(it, teacherId, email) }) {
            throw ConflictException(
                if (email.endsWith(PHONE_LOGIN_DOMAIN)) "Esse celular já é o login de outro professor."
                else "O e-mail $email já está ligado a outro professor.",
            )
        }

        val previous = teacher.loginId?.let { auth.getUser(it) }
        if (previous != null && previous.isPhoneLoginInUse && previous.email != email) return changePhone(previous, email)

        val invited = try {
            auth.generateLink("invite", email, mapOf("name" to teacher.name, "needs_password" to true))
        } catch (e: AuthAdminException) {
            if (e.errorCode != EMAIL_EXISTS) throw e
            null
        }
        invited?.let { auth.updateMetadata(it.user.id, it.user.metadata + ("needs_password" to true)) }

        val resetOwnLogin = reset && previous?.email == email
        val loginId = if (resetOwnLogin) previous?.id else linkLogin(teacher.schoolId, teacherId, email)
        var code = invited?.code

        if (invited == null) {
            val login = loginId?.let { auth.getUser(it) } ?: error("the login of the invited teacher is missing")
            code = codeForConfirmedLogin(login, email, resetOwnLogin)
        }

        if (previous != null && previous.id != loginId && previous.confirmedAt == null) {
            runCatching { auth.deleteUser(previous.id) }.onFailure { log.error("Could not remove the earlier invite", it) }
        }
        return TeacherInvite(code)
    }

    private fun changePhone(previous: AuthUser, email: String): TeacherInvite {
        try {
            auth.updateEmail(previous.id, email)
        } catch (e: AuthAdminException) {
            if (e.errorCode == EMAIL_EXISTS) throw ConflictException("Esse celular já tem um login no app.")
            throw e
        }
        if (!previous.needsPassword) return TeacherInvite(code = null, phoneChanged = true)
        return TeacherInvite(auth.generateLink("recovery", email).code)
    }

    private fun linkLogin(schoolId: Long, teacherId: Long, email: String): UUID = service.run { sql ->
        val user = repository.userIdOf(sql, email) ?: error("the login for the invited teacher was not created")
        if (repository.holdsRoleOutside(sql, user, schoolId)) throw ConflictException("Esse login já pertence a outra escola.")
        repository.link(sql, teacherId, user)
        user
    }

    private fun codeForConfirmedLogin(login: AuthUser, email: String, resetOwnLogin: Boolean): String? {
        if (login.confirmedAt == null || login.needsPassword) return auth.generateLink("recovery", email).code
        if (!resetOwnLogin || !email.endsWith(PHONE_LOGIN_DOMAIN)) return null
        val recovery = auth.generateLink("recovery", email)
        auth.updateMetadata(recovery.user.id, recovery.user.metadata + ("needs_password" to true))
        return recovery.code
    }

    private val AuthUser.isPhoneLoginInUse: Boolean
        get() = confirmedAt != null && email?.endsWith(PHONE_LOGIN_DOMAIN) == true

    private companion object {
        const val PHONE_LOGIN_DOMAIN = "@tel.invalid"
        const val EMAIL_EXISTS = "email_exists"
    }
}
