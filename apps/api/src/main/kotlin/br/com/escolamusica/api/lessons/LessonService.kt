package br.com.escolamusica.api.lessons

import br.com.escolamusica.api.shared.database.ServiceDatabase
import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.database.UserSql
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.BadRequestException
import br.com.escolamusica.api.shared.web.NotFoundException
import com.fasterxml.jackson.databind.ObjectMapper
import org.springframework.stereotype.Service
import java.time.Clock
import java.time.LocalDate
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
