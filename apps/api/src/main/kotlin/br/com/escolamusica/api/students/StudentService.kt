package br.com.escolamusica.api.students

import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.security.Permission
import br.com.escolamusica.api.shared.security.Role
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.NotFoundException
import org.springframework.stereotype.Service
import java.time.Clock
import java.time.LocalDate

@Service
class StudentService(private val db: UserDatabase, private val repository: StudentRepository, private val clock: Clock) {

    fun list(token: UserToken): List<Student> = db.asUser(token) { sql ->
        val caller = sql.caller
        sql.permissions.require(Permission.STUDENTS_VIEW_OWN)
        if (caller.role == Role.OWNER) repository.listForOwner(sql, caller.schoolId) else repository.listForTeacher(sql, caller.schoolId)
    }

    fun get(token: UserToken, id: Long): Student = db.asUser(token) { sql ->
        val caller = sql.caller
        sql.permissions.require(Permission.STUDENTS_VIEW_OWN)
        val student = if (caller.role == Role.OWNER) {
            repository.findForOwner(sql, caller.schoolId, id)
        } else {
            repository.findForTeacher(sql, caller.schoolId, id)
        }
        student ?: throw NotFoundException(NOT_FOUND)
    }

    fun lessonsOf(token: UserToken, id: Long): List<StudentLesson> = db.asUser(token) { sql ->
        val caller = sql.caller
        sql.permissions.require(Permission.STUDENTS_VIEW_OWN)
        val visible = if (caller.role == Role.OWNER) {
            repository.findForOwner(sql, caller.schoolId, id)
        } else {
            repository.findForTeacher(sql, caller.schoolId, id)
        }
        if (visible == null) throw NotFoundException(NOT_FOUND)
        repository.lessonsOf(sql, caller.schoolId, id, LocalDate.now(clock), HISTORY_LIMIT)
    }

    fun create(token: UserToken, student: SaveStudent): Long = db.asUser(token) { sql ->
        val caller = sql.caller
        caller.requireOwner()
        val guardianId = student.guardian?.let { repository.insertGuardian(sql, it) }
        repository.insert(sql, student, guardianId)
    }

    fun update(token: UserToken, id: Long, student: SaveStudent): Long = db.asUser(token) { sql ->
        val caller = sql.caller
        caller.requireOwner()
        if (!repository.studentExists(sql, caller.schoolId, id)) throw NotFoundException(NOT_FOUND)
        val currentGuardian = repository.guardianIdOf(sql, caller.schoolId, id)
        val guardianId = when {
            student.guardian == null -> currentGuardian
            currentGuardian == null -> repository.insertGuardian(sql, student.guardian)
            else -> currentGuardian.also { repository.updateGuardian(sql, caller.schoolId, it, student.guardian) }
        }
        repository.update(sql, caller.schoolId, id, student, guardianId)
        id
    }

    fun delete(token: UserToken, id: Long) {
        db.asUser(token) { sql ->
            val caller = sql.caller
            caller.requireOwner()
            if (!repository.studentExists(sql, caller.schoolId, id)) throw NotFoundException(NOT_FOUND)
            repository.delete(sql, caller.schoolId, id)
        }
    }

    private companion object {
        const val NOT_FOUND = "Aluno não encontrado."
        const val HISTORY_LIMIT = 100
    }
}
