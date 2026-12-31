package br.com.escolamusica.api.enrollments

import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.database.UserSql
import br.com.escolamusica.api.shared.security.Permission
import br.com.escolamusica.api.shared.security.Role
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.BadRequestException
import br.com.escolamusica.api.shared.web.BusinessRuleException
import br.com.escolamusica.api.shared.web.ForbiddenException
import br.com.escolamusica.api.shared.web.NotFoundException
import br.com.escolamusica.api.slots.SlotRepository
import br.com.escolamusica.api.slots.SlotRules
import org.springframework.stereotype.Service
import java.math.BigDecimal

@Service
class EnrollmentService(
    private val db: UserDatabase,
    private val repository: EnrollmentRepository,
    private val slots: SlotRepository,
) {
    fun list(token: UserToken, studentId: Long?): List<EnrollmentDetails> = db.asUser(token) { sql ->
        val caller = sql.caller
        sql.permissions.require(Permission.ENROLLMENTS_VIEW_OWN)
        val rows = when {
            caller.role == Role.OWNER -> repository.listForOwner(sql, caller.schoolId, studentId)
            managesOwn(sql) -> repository.listOfTeacher(
                sql, caller.schoolId, repository.callerTeacherId(sql) ?: throw ForbiddenException(NOT_A_TEACHER), studentId,
                sql.permissions.has(Permission.ENROLLMENT_FEE_VIEW),
            )
            else -> repository.listForTeacher(sql, caller.schoolId, studentId)
        }
        val slots = repository.slotsOf(sql, rows.map { it.id })
        rows.map { EnrollmentDetails(it, slots[it.id].orEmpty()) }
    }

    fun save(token: UserToken, id: Long?, enrollment: SaveEnrollment): Long = db.asUser(token) { sql ->
        val caller = sql.caller
        sql.permissions.require(Permission.ENROLLMENTS_MANAGE)
        val school = caller.schoolId
        if (caller.role != Role.OWNER && enrollment.teacherId != repository.callerTeacherId(sql)) {
            throw ForbiddenException("Você só pode matricular alunos nos seus próprios horários.")
        }
        if (id != null && !repository.lock(sql, school, id)) throw NotFoundException("Matrícula não encontrada.")
        if (enrollment.status == EnrollmentStatus.ENDED && (id == null || repository.statusOf(sql, school, id) != ENDED)) {
            sql.permissions.require(Permission.ENROLLMENTS_END_DELETE)
        }
        val classesPerWeek = requireReferences(sql, school, enrollment)
        val fee = feeOf(sql, school, id, enrollment)
        val slotIds = enrollment.slotIds.distinct().sorted()
        if (enrollment.status == EnrollmentStatus.ACTIVE && slotIds.size != classesPerWeek) {
            throw BusinessRuleException("O plano tem $classesPerWeek aula(s) por semana: escolha $classesPerWeek horário(s).")
        }
        val except = id ?: SlotRepository.NO_ENROLLMENT
        slotIds.forEach { checkSlot(sql, school, enrollment, it, except) }
        val saved = if (id == null) {
            repository.insert(sql, enrollment.copy(monthlyFee = fee))
        } else {
            repository.deleteLinks(sql, id)
            repository.update(sql, school, id, enrollment.copy(monthlyFee = fee))
            id
        }
        repository.insertLinks(sql, saved, slotIds)
        saved
    }

    fun delete(token: UserToken, id: Long) {
        db.asUser(token) { sql ->
            val caller = sql.caller
            sql.permissions.require(Permission.ENROLLMENTS_END_DELETE)
            if (!repository.lock(sql, caller.schoolId, id)) throw NotFoundException("Matrícula não encontrada.")
            repository.delete(sql, caller.schoolId, id)
        }
    }

    private fun managesOwn(sql: UserSql): Boolean =
        sql.permissions.has(Permission.ENROLLMENTS_MANAGE) || sql.permissions.has(Permission.ENROLLMENTS_END_DELETE) ||
            sql.permissions.has(Permission.ENROLLMENT_FEE_VIEW)

    private fun feeOf(sql: UserSql, school: Long, id: Long?, enrollment: SaveEnrollment): BigDecimal {
        if (sql.permissions.has(Permission.ENROLLMENT_FEE_VIEW)) {
            if (enrollment.monthlyFee.signum() <= 0) throw BadRequestException("A mensalidade precisa ser maior que zero.")
            return enrollment.monthlyFee
        }
        val current = id?.let { repository.feeOf(sql, school, it) }
        return current ?: repository.planPrice(sql, school, enrollment.planId, enrollment.instrumentId) ?: throw NotFoundException("Plano não encontrado.")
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
        val clash = slots.bookedSpansOfStudent(sql, enrollment.studentId, slot.weekday, except)
            .any { SlotRules.overlaps(it.startTime, it.durationMin, slot.startTime, slot.durationMin) }
        if (clash) throw BusinessRuleException("O aluno já tem outra aula nesse horário ($label).")
    }

    private companion object {
        const val ENDED = "ended"
        const val NOT_A_TEACHER = "Só o professor tem matrículas próprias."
    }
}
