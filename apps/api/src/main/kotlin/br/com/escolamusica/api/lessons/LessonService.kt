package br.com.escolamusica.api.lessons

import br.com.escolamusica.api.shared.database.ServiceDatabase
import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.database.UserSql
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.BadRequestException
import br.com.escolamusica.api.shared.web.BusinessRuleException
import br.com.escolamusica.api.shared.web.NotFoundException
import com.fasterxml.jackson.databind.ObjectMapper
import org.springframework.stereotype.Service
import java.time.Clock
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.temporal.ChronoUnit

@Service
class LessonService(
    private val db: UserDatabase,
    private val service: ServiceDatabase,
    private val repository: LessonRepository,
    private val clock: Clock,
    private val json: ObjectMapper,
) {
    fun generate(token: UserToken, date: LocalDate): Int = generatePeriod(token, date, date)

    private fun generatePeriod(token: UserToken, from: LocalDate, to: LocalDate): Int =
        generateForSchool(db.asUser(token) { it.caller.schoolId }, from, to)

    fun generateForSchool(schoolId: Long, from: LocalDate, to: LocalDate): Int =
        service.run { sql ->
            generable(from, to).sumOf { date ->
                val created = repository.insertMissing(sql, schoolId, date)
                if (!date.isBefore(LocalDate.now(clock))) {
                    repository.deleteUnmarkedAttendanceOfLeavers(sql, schoolId, date)
                    repository.deleteUntouchedWithoutStudents(sql, schoolId, date)
                }
                repository.insertMissingAttendance(sql, schoolId, date)
                created
            }
        }

    fun listPeriod(token: UserToken, from: LocalDate, to: LocalDate): LessonsOfPeriod {
        if (to.isBefore(from) || ChronoUnit.DAYS.between(from, to) >= MAX_PERIOD_DAYS) {
            throw BadRequestException("Escolha um período de até $MAX_PERIOD_DAYS dias.")
        }
        generatePeriod(token, from, to)
        return db.asUser(token) { sql ->
            val schoolId = sql.caller.schoolId
            val lessons = repository.listInPeriod(sql, schoolId, from, to)
            val attendance = repository.attendanceOf(sql, schoolId, lessons.map { it.id }).groupBy { it.lessonId }
            LessonsOfPeriod(
                lessons.map { LessonDetails(it, attendance[it.id].orEmpty()) },
                repository.holidaysInPeriod(sql, schoolId, from, to),
            )
        }
    }

    fun saveRecord(token: UserToken, id: Long, report: String?, marks: List<AttendanceMark>): Long = db.asUser(token) { sql ->
        requireVisible(sql, id)
        val entries = marks.map { mapOf("student_id" to it.studentId, "status" to it.status, "note" to it.note) }
        repository.saveRecord(sql, id, report, json.writeValueAsString(entries))
        id
    }

    fun setCancelled(token: UserToken, id: Long, cancelled: Boolean): Long = db.asUser(token) { sql ->
        sql.caller.requireOwner()
        requireVisible(sql, id)
        if (repository.hasMove(sql, id)) throw BusinessRuleException("Esta aula foi movida: desfaça a mudança antes de cancelar ou reativar.")
        if (cancelled) repository.cancel(sql, id) else repository.restore(sql, id)
        id
    }

    fun scheduleMakeup(token: UserToken, id: Long, makeup: MakeupCommand): Long = db.asUser(token) { sql ->
        requireVisible(sql, id)
        repository.scheduleMakeup(sql, id, makeup)
    }

    fun unscheduleMakeup(token: UserToken, id: Long, studentId: Long) {
        db.asUser(token) { sql ->
            requireVisible(sql, id)
            repository.unscheduleMakeup(sql, id, studentId)
        }
    }

    fun move(token: UserToken, id: Long, command: MoveCommand): Long {
        val (schoolId, lesson, students) = db.asUser(token) { sql ->
            requireVisible(sql, id)
            val schoolId = sql.caller.schoolId
            Triple(schoolId, repository.findMovable(sql, schoolId, id), repository.studentsOf(sql, id))
        }
        requireMovable(lesson, command)
        generateForSchool(schoolId, command.date, command.date)
        return service.run { sql ->
            if (!repository.roomExists(sql, schoolId, command.roomId)) throw NotFoundException("Sala não encontrada.")
            if (repository.isHoliday(sql, schoolId, command.date)) throw BusinessRuleException("Este dia é feriado: escolha outra data.")
            val slot = TimeSlot(command.date, command.startTime, lesson.durationMin)
            repository.timeTaken(sql, schoolId, slot, lesson.teacherId, command.roomId, students, lesson.id)?.let { throw BusinessRuleException(it) }
            if (lesson.movedFromId == null) {
                repository.cancel(sql, lesson.id)
                repository.insertMoved(sql, schoolId, lesson, command)
            } else {
                repository.reschedule(sql, lesson.id, command)
                lesson.id
            }
        }
    }

    fun undoMove(token: UserToken, id: Long) {
        val (schoolId, pair) = db.asUser(token) { sql ->
            requireVisible(sql, id)
            val schoolId = sql.caller.schoolId
            schoolId to (repository.movePair(sql, schoolId, id) ?: throw BusinessRuleException("Esta aula não foi movida."))
        }
        service.run { sql ->
            val original = repository.findMovable(sql, schoolId, pair.originalId)
            val moved = repository.findMovable(sql, schoolId, pair.movedId)
            if (moved.registered) throw BusinessRuleException("A aula movida já foi registrada: não dá para desfazer.")
            if (hasEnded(original)) throw BusinessRuleException("O dia original já passou: não dá para voltar a ele.")
            val slot = TimeSlot(original.date, original.startTime, original.durationMin)
            val students = repository.studentsOf(sql, original.id)
            repository.timeTaken(sql, schoolId, slot, original.teacherId, original.roomId, students, moved.id)?.let { throw BusinessRuleException(it) }
            repository.delete(sql, moved.id)
            repository.restore(sql, original.id)
        }
    }

    private fun requireMovable(lesson: MovableLesson, command: MoveCommand) {
        val reason = when {
            lesson.status == "cancelled" -> "Aula cancelada não pode ser movida."
            lesson.isMakeup -> "Reposição não se move aqui: use Remarcar reposição."
            lesson.registered -> "Esta aula já foi registrada: não dá para mover."
            hasEnded(lesson) -> "Esta aula já aconteceu: não dá para mover."
            LocalDateTime.of(command.date, command.startTime).isBefore(LocalDateTime.now(clock)) -> "O novo horário não pode ser no passado."
            command.date == lesson.date && command.startTime == lesson.startTime && command.roomId == lesson.roomId ->
                "Escolha outra data, hora ou sala."
            else -> null
        }
        if (reason != null) throw BusinessRuleException(reason)
    }

    private fun hasEnded(lesson: MovableLesson) =
        !LocalDateTime.of(lesson.date, lesson.startTime).plusMinutes(lesson.durationMin.toLong()).isAfter(LocalDateTime.now(clock))

    fun saveHoliday(token: UserToken, date: LocalDate, name: String?) {
        db.asUser(token) { sql ->
            val caller = sql.caller
            caller.requireOwner()
            repository.upsertHoliday(sql, caller.schoolId, date, name?.trim()?.ifEmpty { null })
        }
    }

    fun deleteHoliday(token: UserToken, date: LocalDate) {
        db.asUser(token) { sql ->
            val caller = sql.caller
            caller.requireOwner()
            if (repository.deleteHoliday(sql, caller.schoolId, date) == 0) throw NotFoundException("Feriado não encontrado.")
        }
    }

    private fun requireVisible(sql: UserSql, id: Long) {
        if (!repository.exists(sql, sql.caller.schoolId, id)) throw NotFoundException("Aula não encontrada.")
    }

    private fun generable(from: LocalDate, to: LocalDate) = generateSequence(from) { it.plusDays(1) }.takeWhile { !it.isAfter(to) }

    private companion object {
        const val MAX_PERIOD_DAYS = 31L
    }
}
