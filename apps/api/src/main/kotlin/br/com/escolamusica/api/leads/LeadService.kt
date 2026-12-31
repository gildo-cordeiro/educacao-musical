package br.com.escolamusica.api.leads

import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.database.UserSql
import br.com.escolamusica.api.shared.security.Permission
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.BadRequestException
import br.com.escolamusica.api.shared.web.BusinessRuleException
import br.com.escolamusica.api.shared.web.ForbiddenException
import br.com.escolamusica.api.shared.web.NotFoundException
import org.springframework.stereotype.Service

@Service
class LeadService(private val db: UserDatabase, private val repository: LeadRepository) {

    fun list(token: UserToken): List<LeadRecord> = db.asUser(token) { sql ->
        val permissions = sql.permissions
        if (!permissions.has(Permission.TRIAL_RESULT) && !permissions.has(Permission.LEADS_MANAGE)) permissions.require(Permission.TRIAL_RESULT)
        repository.list(sql, sql.caller.schoolId)
    }

    fun create(token: UserToken, lead: SaveLead): Long = db.asUser(token) { sql ->
        val caller = sql.caller
        sql.permissions.require(Permission.LEADS_MANAGE)
        val own = ownTeacher(sql)
        val toSave = if (own == null) lead else lead.copy(teacherId = own, status = null)
        requireOfSchool(sql, caller.schoolId, toSave)
        repository.insert(sql, toSave)
    }

    fun update(token: UserToken, id: Long, lead: SaveLead): Long = db.asUser(token) { sql ->
        val caller = sql.caller
        sql.permissions.require(Permission.LEADS_MANAGE)
        val own = ownTeacher(sql)
        val current = repository.statusOf(sql, caller.schoolId, id) ?: throw NotFoundException(NOT_FOUND)
        if (own != null && current == ENROLLED) throw BusinessRuleException("Este interessado já está matriculado.")
        val toSave = if (own == null) lead else lead.copy(teacherId = own)
        requireOfSchool(sql, caller.schoolId, toSave)
        val canSetResult = own == null || sql.permissions.has(Permission.TRIAL_RESULT)
        val status = if (current == ENROLLED || !canSetResult) current else toSave.status ?: current
        repository.update(sql, caller.schoolId, id, toSave, status)
        id
    }

    fun setStatus(token: UserToken, id: Long, status: String): Long = db.asUser(token) { sql ->
        val caller = sql.caller
        sql.permissions.require(Permission.TRIAL_RESULT)
        val current = repository.statusOf(sql, caller.schoolId, id) ?: throw NotFoundException(NOT_FOUND)
        if (current == ENROLLED) throw BusinessRuleException("Este interessado já está matriculado.")
        repository.setStatus(sql, caller.schoolId, id, status)
        id
    }

    fun markEnrolled(token: UserToken, id: Long, studentId: Long): Long = db.asUser(token) { sql ->
        val caller = sql.caller
        sql.permissions.require(Permission.LEADS_MANAGE)
        val current = repository.statusOf(sql, caller.schoolId, id) ?: throw NotFoundException(NOT_FOUND)
        if (current == ENROLLED) throw BusinessRuleException("Este interessado já está matriculado.")
        if (!repository.studentExists(sql, caller.schoolId, studentId)) throw BadRequestException("Escolha um aluno cadastrado.")
        repository.markEnrolled(sql, caller.schoolId, id, studentId)
        id
    }

    fun delete(token: UserToken, id: Long) {
        db.asUser(token) { sql ->
            val caller = sql.caller
            caller.requireOwner()
            if (repository.statusOf(sql, caller.schoolId, id) == null) throw NotFoundException(NOT_FOUND)
            repository.delete(sql, caller.schoolId, id)
        }
    }

    private fun ownTeacher(sql: UserSql): Long? =
        if (sql.caller.isOwner) null else repository.callerTeacherId(sql) ?: throw ForbiddenException("Seu login não está ligado a um professor.")

    private fun requireOfSchool(sql: UserSql, schoolId: Long, lead: SaveLead) {
        if (lead.instrumentId != null && !repository.instrumentExists(sql, schoolId, lead.instrumentId)) {
            throw BadRequestException("Escolha um instrumento cadastrado.")
        }
        if (lead.teacherId != null && !repository.teacherExists(sql, schoolId, lead.teacherId)) {
            throw BadRequestException("Escolha um professor cadastrado.")
        }
    }

    private companion object {
        const val NOT_FOUND = "Interessado não encontrado."
        const val ENROLLED = "enrolled"
    }
}
