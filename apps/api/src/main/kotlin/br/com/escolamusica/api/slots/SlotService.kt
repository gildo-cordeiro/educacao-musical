package br.com.escolamusica.api.slots

import br.com.escolamusica.api.lessons.LessonRepository
import br.com.escolamusica.api.shared.database.ServiceDatabase
import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.database.UserSql
import br.com.escolamusica.api.shared.security.Permission
import br.com.escolamusica.api.shared.security.Role
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.BusinessRuleException
import br.com.escolamusica.api.shared.web.ConflictException
import br.com.escolamusica.api.shared.web.ForbiddenException
import br.com.escolamusica.api.shared.web.NotFoundException
import org.postgresql.util.PSQLException
import org.springframework.dao.DataIntegrityViolationException
import org.springframework.stereotype.Service
import java.time.Clock
import java.time.LocalDate

@Service
class SlotService(
    private val db: UserDatabase,
    private val service: ServiceDatabase,
    private val repository: SlotRepository,
    private val lessons: LessonRepository,
    private val clock: Clock,
) {
    fun list(token: UserToken): List<SlotDetails> = db.asUser(token) { sql ->
        val caller = sql.caller
        val rows = repository.list(sql, caller.schoolId)
        val ids = rows.map { it.id }
        val students = if (caller.role == Role.OWNER) {
            repository.studentsOfOwner(sql, caller.schoolId, ids)
        } else {
            repository.studentsOfTeacher(sql, caller.schoolId, ids)
        }
        rows.map { SlotDetails(it, students[it.id].orEmpty()) }
    }

    fun create(token: UserToken, slot: SaveSlot): Long = db.asUser(token) { sql ->
        val caller = sql.caller
        sql.permissions.require(Permission.SLOTS_MANAGE)
        val toSave = ofCaller(sql, slot)
        requireValid(sql, caller.schoolId, toSave)
        translatingConflicts { repository.insert(sql, toSave) }
    }

    fun update(token: UserToken, id: Long, slot: SaveSlot): Long = db.asUser(token) { sql ->
        val caller = sql.caller
        sql.permissions.require(Permission.SLOTS_MANAGE)
        val toSave = ofCaller(sql, slot)
        val current = repository.lock(sql, caller.schoolId, id) ?: throw NotFoundException(NOT_FOUND)
        requireValid(sql, caller.schoolId, toSave)
        val taken = repository.takenSpots(sql, id, SlotRepository.NO_ENROLLMENT)
        if (taken > 0) requireKeepsStudents(current, toSave, taken)
        val durationMin = toSave.durationMin ?: current.durationMin
        translatingConflicts { repository.update(sql, caller.schoolId, id, toSave, durationMin) }
        if (moved(current, toSave, durationMin)) {
            service.run { lessons.deleteUntouchedOfSlot(it, caller.schoolId, id, LocalDate.now(clock)) }
        }
        id
    }

    fun delete(token: UserToken, id: Long) {
        db.asUser(token) { sql ->
            val caller = sql.caller
            sql.permissions.require(Permission.SLOTS_MANAGE)
            repository.lock(sql, caller.schoolId, id) ?: throw NotFoundException(NOT_FOUND)
            if (repository.takenSpots(sql, id, SlotRepository.NO_ENROLLMENT) > 0) {
                throw BusinessRuleException("Este horário tem alunos matriculados: tire-os nas matrículas antes.")
            }
            service.run { lessons.deleteUntouchedOfSlot(it, caller.schoolId, id, null) }
            repository.delete(sql, caller.schoolId, id)
        }
    }

    private fun ofCaller(sql: UserSql, slot: SaveSlot): SaveSlot {
        if (sql.caller.isOwner) return slot
        val own = repository.callerTeacherId(sql) ?: throw ForbiddenException("Seu login não está ligado a um professor.")
        return slot.copy(teacherId = own)
    }

    private fun requireValid(sql: UserSql, schoolId: Long, slot: SaveSlot) {
        SlotRules.capacityError(slot.kind, slot.capacity)?.let { throw BusinessRuleException(it) }
        if (!repository.teacherExists(sql, schoolId, slot.teacherId)) throw NotFoundException("Professor não encontrado.")
        if (!repository.roomExists(sql, schoolId, slot.roomId)) throw NotFoundException("Sala não encontrada.")
    }

    private fun requireKeepsStudents(current: SlotRecord, slot: SaveSlot, taken: Int) {
        if (slot.teacherId != current.teacherId) {
            throw BusinessRuleException("Este horário tem alunos matriculados: não dá para trocar o professor.")
        }
        if (!slot.active) {
            throw BusinessRuleException("Este horário tem alunos matriculados: tire-os nas matrículas antes de desativar.")
        }
        if (slot.capacity < taken) {
            throw BusinessRuleException("Este horário já tem $taken alunos: as vagas não podem ser menos que isso.")
        }
    }

    private fun moved(current: SlotRecord, slot: SaveSlot, durationMin: Int) =
        current.weekday != slot.weekday || current.startTime != slot.startTime || current.durationMin != durationMin ||
            current.roomId != slot.roomId || current.teacherId != slot.teacherId || current.active != slot.active

    private fun <T> translatingConflicts(write: () -> T): T = try {
        write()
    } catch (e: DataIntegrityViolationException) {
        val constraint = generateSequence<Throwable>(e) { it.cause }.filterIsInstance<PSQLException>()
            .firstOrNull()?.serverErrorMessage?.constraint
        throw when (constraint) {
            "slots_room_conflict" -> ConflictException("Essa sala já está ocupada nesse dia e horário.")
            "slots_teacher_conflict" -> ConflictException("Esse professor já tem outro horário nesse dia e hora.")
            else -> e
        }
    }

    private companion object {
        const val NOT_FOUND = "Horário não encontrado."
    }
}
