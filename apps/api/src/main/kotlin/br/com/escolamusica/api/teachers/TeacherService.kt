package br.com.escolamusica.api.teachers

import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.database.UserSql
import br.com.escolamusica.api.shared.security.Permission
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.BadRequestException
import br.com.escolamusica.api.shared.web.NotFoundException
import org.springframework.stereotype.Service

@Service
class TeacherService(private val db: UserDatabase, private val repository: TeacherRepository) {

    fun list(token: UserToken): List<TeacherDetails> = db.asUser(token) { sql ->
        val caller = sql.caller
        if (!caller.isOwner) {
            sql.permissions.require(Permission.TEACHERS_MANAGE)
            val instruments = repository.directoryInstruments(sql)
            return@asUser repository.directory(sql).map { TeacherDetails(it, instruments[it.id].orEmpty()) }
        }
        val instruments = repository.instrumentsOf(sql, caller.schoolId)
        val logins = repository.logins(sql)
        repository.list(sql, caller.schoolId).map { row ->
            val login = logins[row.id]
            TeacherDetails(row.copy(loginEmail = login?.first, invitePending = login?.second ?: false), instruments[row.id].orEmpty())
        }
    }

    fun create(token: UserToken, teacher: SaveTeacher): Long = db.asUser(token) { sql ->
        val caller = sql.caller
        if (!caller.isOwner) {
            sql.permissions.require(Permission.TEACHERS_MANAGE)
            requireInstrumentsOfSchool(sql, caller.schoolId, teacher.instrumentIds)
            return@asUser repository.saveAsTeacher(sql, null, teacher)
        }
        requireInstrumentsOfSchool(sql, caller.schoolId, teacher.instrumentIds)
        val id = repository.insert(sql, teacher)
        repository.replaceInstruments(sql, id, teacher.instrumentIds)
        id
    }

    fun update(token: UserToken, id: Long, teacher: SaveTeacher): Long = db.asUser(token) { sql ->
        val caller = sql.caller
        if (!caller.isOwner) {
            sql.permissions.require(Permission.TEACHERS_MANAGE)
            if (repository.directory(sql).none { it.id == id }) throw NotFoundException(NOT_FOUND)
            requireInstrumentsOfSchool(sql, caller.schoolId, teacher.instrumentIds)
            return@asUser repository.saveAsTeacher(sql, id, teacher)
        }
        requireInstrumentsOfSchool(sql, caller.schoolId, teacher.instrumentIds)
        if (repository.update(sql, caller.schoolId, id, teacher) == 0) throw NotFoundException(NOT_FOUND)
        repository.replaceInstruments(sql, id, teacher.instrumentIds)
        id
    }

    fun delete(token: UserToken, id: Long) {
        db.asUser(token) { sql ->
            val caller = sql.caller
            if (!caller.isOwner) {
                sql.permissions.require(Permission.TEACHERS_MANAGE)
                if (repository.directory(sql).none { it.id == id }) throw NotFoundException(NOT_FOUND)
                repository.removeAsTeacher(sql, id)
                return@asUser
            }
            if (repository.delete(sql, caller.schoolId, id) == 0) throw NotFoundException(NOT_FOUND)
        }
    }

    private fun requireInstrumentsOfSchool(sql: UserSql, schoolId: Long, ids: List<Long>) {
        if (ids.isEmpty()) return
        if (repository.countInstruments(sql, schoolId, ids) != ids.toSet().size.toLong()) {
            throw BadRequestException("Escolha só instrumentos cadastrados na escola.")
        }
    }

    private companion object {
        const val NOT_FOUND = "Professor não encontrado."
    }
}
