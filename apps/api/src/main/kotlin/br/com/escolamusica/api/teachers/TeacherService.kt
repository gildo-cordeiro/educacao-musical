package br.com.escolamusica.api.teachers

import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.database.UserSql
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.BadRequestException
import br.com.escolamusica.api.shared.web.NotFoundException
import org.springframework.stereotype.Service

@Service
class TeacherService(private val db: UserDatabase, private val repository: TeacherRepository) {

    fun list(token: UserToken): List<TeacherDetails> = db.asUser(token) { sql ->
        val caller = sql.caller
        caller.requireOwner()
        val instruments = repository.instrumentsOf(sql, caller.schoolId)
        val logins = repository.logins(sql)
        repository.list(sql, caller.schoolId).map { row ->
            val login = logins[row.id]
            TeacherDetails(row.copy(loginEmail = login?.first, invitePending = login?.second ?: false), instruments[row.id].orEmpty())
        }
    }

    fun create(token: UserToken, teacher: SaveTeacher): Long = db.asUser(token) { sql ->
        val caller = sql.caller
        caller.requireOwner()
        requireInstrumentsOfSchool(sql, caller.schoolId, teacher.instrumentIds)
        val id = repository.insert(sql, teacher)
        repository.replaceInstruments(sql, id, teacher.instrumentIds)
        id
    }

    fun update(token: UserToken, id: Long, teacher: SaveTeacher): Long = db.asUser(token) { sql ->
        val caller = sql.caller
        caller.requireOwner()
        requireInstrumentsOfSchool(sql, caller.schoolId, teacher.instrumentIds)
        if (repository.update(sql, caller.schoolId, id, teacher) == 0) throw NotFoundException(NOT_FOUND)
        repository.replaceInstruments(sql, id, teacher.instrumentIds)
        id
    }

    fun delete(token: UserToken, id: Long) {
        db.asUser(token) { sql ->
            val caller = sql.caller
            caller.requireOwner()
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
