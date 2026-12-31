package br.com.escolamusica.api.students

import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.database.UserSql
import br.com.escolamusica.api.shared.security.Permission
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.NotFoundException
import org.springframework.stereotype.Service
import java.time.Clock
import java.time.LocalDate

@Service
class StudentService(private val db: UserDatabase, private val repository: StudentRepository, private val clock: Clock) {

    fun list(token: UserToken): List<Student> = db.asUser(token) { sql ->
        val view = viewOf(sql)
        repository.list(sql, sql.caller.schoolId, view.everyone, view.withCpf)
    }

    fun get(token: UserToken, id: Long): Student = db.asUser(token) { sql ->
        val view = viewOf(sql)
        repository.find(sql, sql.caller.schoolId, id, view.everyone, view.withCpf) ?: throw NotFoundException(NOT_FOUND)
    }

    fun lessonsOf(token: UserToken, id: Long): List<StudentLesson> = db.asUser(token) { sql ->
        val caller = sql.caller
        val view = viewOf(sql)
        if (repository.find(sql, caller.schoolId, id, view.everyone, view.withCpf) == null) throw NotFoundException(NOT_FOUND)
        repository.lessonsOf(sql, caller.schoolId, id, LocalDate.now(clock), HISTORY_LIMIT)
    }

    fun create(token: UserToken, student: SaveStudent): Long = db.asUser(token) { sql ->
        sql.permissions.require(Permission.STUDENTS_MANAGE)
        val guardianId = student.guardian?.let { repository.insertGuardian(sql, it, sql.permissions.has(Permission.GUARDIAN_CPF_VIEW)) }
        repository.insert(sql, student, guardianId)
    }

    fun update(token: UserToken, id: Long, student: SaveStudent): Long = db.asUser(token) { sql ->
        val caller = sql.caller
        sql.permissions.require(Permission.STUDENTS_MANAGE)
        val withCpf = sql.permissions.has(Permission.GUARDIAN_CPF_VIEW)
        if (!repository.studentExists(sql, caller.schoolId, id)) throw NotFoundException(NOT_FOUND)
        val currentGuardian = repository.guardianIdOf(sql, caller.schoolId, id)
        val guardianId = when {
            student.guardian == null -> currentGuardian
            currentGuardian == null -> repository.insertGuardian(sql, student.guardian, withCpf)
            else -> currentGuardian.also { repository.updateGuardian(sql, caller.schoolId, it, student.guardian, withCpf) }
        }
        repository.update(sql, caller.schoolId, id, student, guardianId)
        id
    }

    fun delete(token: UserToken, id: Long) {
        db.asUser(token) { sql ->
            val caller = sql.caller
            sql.permissions.require(Permission.STUDENTS_DELETE)
            if (!repository.studentExists(sql, caller.schoolId, id)) throw NotFoundException(NOT_FOUND)
            repository.delete(sql, caller.schoolId, id)
        }
    }

    private class View(val everyone: Boolean, val withCpf: Boolean)

    private fun viewOf(sql: UserSql): View {
        val everyone = sql.permissions.has(Permission.STUDENTS_VIEW_OTHERS) || sql.permissions.has(Permission.STUDENTS_MANAGE)
        if (!everyone) sql.permissions.require(Permission.STUDENTS_VIEW_OWN)
        return View(everyone, sql.permissions.has(Permission.GUARDIAN_CPF_VIEW))
    }

    private companion object {
        const val NOT_FOUND = "Aluno não encontrado."
        const val HISTORY_LIMIT = 400
    }
}
