package br.com.escolamusica.api.enrollments

import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.database.UserSql
import br.com.escolamusica.api.shared.security.Permission
import br.com.escolamusica.api.shared.security.Role
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.BusinessRuleException
import br.com.escolamusica.api.shared.web.NotFoundException
import br.com.escolamusica.api.slots.SlotRepository
import br.com.escolamusica.api.slots.SlotRules
import org.springframework.stereotype.Service

@Service
class EnrollmentService(
    private val db: UserDatabase,
    private val repository: EnrollmentRepository,
    private val slots: SlotRepository,
) {
    fun list(token: UserToken, studentId: Long?): List<EnrollmentDetails> = db.asUser(token) { sql ->
        val caller = sql.caller
        sql.permissions.require(Permission.ENROLLMENTS_VIEW_OWN)
        val rows = if (caller.role == Role.OWNER) {
            repository.listForOwner(sql, caller.schoolId, studentId)
        } else {
            repository.listForTeacher(sql, caller.schoolId, studentId)
        }
        val slots = repository.slotsOf(sql, rows.map { it.id })
        rows.map { EnrollmentDetails(it, slots[it.id].orEmpty()) }
    }

    fun save(token: UserToken, id: Long?, enrollment: SaveEnrollment): Long = db.asUser(token) { sql ->
        val caller = sql.caller
        caller.requireOwner()
        val school = caller.schoolId
        if (id != null && !repository.lock(sql, school, id)) throw NotFoundException("Matrícula não encontrada.")
        val classesPerWeek = requireReferences(sql, school, enrollment)
        val slotIds = enrollment.slotIds.distinct().sorted()
        if (enrollment.status == EnrollmentStatus.ACTIVE && slotIds.size != classesPerWeek) {
            throw BusinessRuleException("O plano tem $classesPerWeek aula(s) por semana: escolha $classesPerWeek horário(s).")
        }
        val except = id ?: SlotRepository.NO_ENROLLMENT
        slotIds.forEach { checkSlot(sql, school, enrollment, it, except) }
        val saved = if (id == null) {
            repository.insert(sql, enrollment)
        } else {
            repository.deleteLinks(sql, id)
            repository.update(sql, school, id, enrollment)
            id
        }
        repository.insertLinks(sql, saved, slotIds)
        saved
    }

    fun delete(token: UserToken, id: Long) {
        db.asUser(token) { sql ->
            val caller = sql.caller
            caller.requireOwner()
            if (!repository.lock(sql, caller.schoolId, id)) throw NotFoundException("Matrícula não encontrada.")
            repository.delete(sql, caller.schoolId, id)
        }
    }

    private fun requireReferences(sql: UserSql, school: Long, enrollment: SaveEnrollment): Int {
        if (!repository.studentExists(sql, school, enrollment.studentId)) throw NotFoundException("Aluno não encontrado.")
        if (!repository.instrumentExists(sql, school, enrollment.instrumentId)) throw NotFoundException("Instrumento não encontrado.")
        if (!slots.teacherExists(sql, school, enrollment.teacherId)) throw NotFoundException("Professor não encontrado.")
        return repository.classesPerWeek(sql, school, enrollment.planId) ?: throw NotFoundException("Plano não encontrado.")
    }

    private fun checkSlot(sql: UserSql, school: Long, enrollment: SaveEnrollment, slotId: Long, except: Long) {
        val slot = slots.lock(sql, school, slotId) ?: throw NotFoundException("Horário não encontrado.")
        val label = SlotRules.label(slot.weekday, slot.startTime)
        if (slot.teacherId != enrollment.teacherId) throw BusinessRuleException("O horário de $label é de outro professor.")
        if (enrollment.status != EnrollmentStatus.ACTIVE) return
        if (!slot.active) throw BusinessRuleException("O horário de $label está desativado.")
        if (slots.takenSpots(sql, school, slot.id, except) >= slot.capacity) {
            throw BusinessRuleException("O horário de $label já está cheio.")
        }
        val clash = slots.bookedSpansOfStudent(sql, school, enrollment.studentId, slot.weekday, except)
            .any { SlotRules.overlaps(it.startTime, it.durationMin, slot.startTime, slot.durationMin) }
        if (clash) throw BusinessRuleException("O aluno já tem outra aula nesse horário ($label).")
    }
}
