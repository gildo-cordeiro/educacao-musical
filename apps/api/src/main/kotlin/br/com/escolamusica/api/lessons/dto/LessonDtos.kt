package br.com.escolamusica.api.lessons.dto

import br.com.escolamusica.api.lessons.AttendanceMark
import br.com.escolamusica.api.lessons.AttendanceRecord
import br.com.escolamusica.api.lessons.HolidayRecord
import br.com.escolamusica.api.lessons.LessonDetails
import br.com.escolamusica.api.lessons.LessonsOfPeriod
import br.com.escolamusica.api.lessons.MakeupCommand
import br.com.escolamusica.api.lessons.MakeupRecord
import br.com.escolamusica.api.lessons.MoveCommand
import br.com.escolamusica.api.shared.web.BadRequestException
import jakarta.validation.Valid
import jakarta.validation.constraints.Pattern
import jakarta.validation.constraints.Positive
import jakarta.validation.constraints.Size
import java.time.LocalDate
import java.time.LocalTime
import java.time.format.DateTimeParseException

data class LessonsGeneratedResponse(val created: Int)

data class LessonIdResponse(val id: Long)

data class MakeupResponse(val lessonId: Long, val date: String, val startTime: String, val roomId: Long)

data class AttendanceResponse(
    val studentId: Long,
    val studentName: String,
    val status: String?,
    val note: String?,
    val makeup: MakeupResponse?,
)

data class LessonResponse(
    val id: Long,
    val date: String,
    val startTime: String,
    val durationMin: Int,
    val status: String,
    val report: String?,
    val roomId: Long,
    val roomName: String,
    val teacherId: Long,
    val teacherName: String,
    val makeupForDate: String?,
    val movedFromDate: String?,
    val movedToDate: String?,
    val attendance: List<AttendanceResponse>,
)

data class HolidayResponse(val date: String, val name: String?)

data class LessonsResponse(val lessons: List<LessonResponse>, val holidays: List<HolidayResponse>)

fun MakeupRecord.toResponse() = MakeupResponse(lessonId, date.toString(), startTime.toString(), roomId)

fun AttendanceRecord.toResponse() = AttendanceResponse(studentId, studentName, status, note, makeup?.toResponse())

fun LessonDetails.toResponse() = LessonResponse(
    id = lesson.id,
    date = lesson.date.toString(),
    startTime = lesson.startTime.toString(),
    durationMin = lesson.durationMin,
    status = lesson.status,
    report = lesson.report,
    roomId = lesson.roomId,
    roomName = lesson.roomName,
    teacherId = lesson.teacherId,
    teacherName = lesson.teacherName,
    makeupForDate = lesson.makeupForDate?.toString(),
    movedFromDate = lesson.movedFromDate?.toString(),
    movedToDate = lesson.movedToDate?.toString(),
    attendance = attendance.map { it.toResponse() },
)

fun HolidayRecord.toResponse() = HolidayResponse(date.toString(), name)

fun LessonsOfPeriod.toResponse() = LessonsResponse(lessons.map { it.toResponse() }, holidays.map { it.toResponse() })

data class AttendanceMarkRequest(
    @field:Positive(message = "Aluno inválido.")
    val studentId: Long = 0,
    @field:Pattern(regexp = "present|absent|absent_makeup", message = "Escolha Presente, Faltou ou Faltou com reposição.")
    val status: String? = null,
    @field:Size(max = 500, message = "A observação pode ter no máximo 500 caracteres.")
    val note: String? = null,
)

data class SaveLessonRecordRequest(
    @field:Size(max = 5000, message = "O relatório pode ter no máximo 5000 caracteres.")
    val report: String? = null,
    @field:Valid
    val attendance: List<AttendanceMarkRequest> = emptyList(),
) {
    fun toMarks() = attendance.map { AttendanceMark(it.studentId, it.status, it.note) }
}

data class LessonStatusRequest(val cancelled: Boolean = false)

data class HolidayRequest(
    @field:Size(max = 100, message = "O nome do feriado pode ter no máximo 100 caracteres.")
    val name: String? = null,
)

data class MakeupRequest(
    @field:Positive(message = "Escolha o aluno.")
    val studentId: Long = 0,
    @field:Pattern(regexp = "\\d{4}-\\d{2}-\\d{2}", message = "Informe a data da reposição.")
    val date: String = "",
    @field:Pattern(regexp = "\\d{2}:\\d{2}(:\\d{2})?", message = "Informe o horário da reposição.")
    val startTime: String = "",
    @field:Positive(message = "Escolha a sala.")
    val roomId: Long = 0,
) {
    fun toCommand(): MakeupCommand = try {
        MakeupCommand(studentId, LocalDate.parse(date), LocalTime.parse(startTime), roomId)
    } catch (e: DateTimeParseException) {
        throw BadRequestException("Informe a data e o horário da reposição.")
    }
}

data class MoveRequest(
    @field:Pattern(regexp = "\\d{4}-\\d{2}-\\d{2}", message = "Informe a nova data da aula.")
    val date: String = "",
    @field:Pattern(regexp = "\\d{2}:\\d{2}(:\\d{2})?", message = "Informe o novo horário da aula.")
    val startTime: String = "",
    @field:Positive(message = "Escolha a sala.")
    val roomId: Long = 0,
) {
    fun toCommand(): MoveCommand = try {
        MoveCommand(LocalDate.parse(date), LocalTime.parse(startTime), roomId)
    } catch (e: DateTimeParseException) {
        throw BadRequestException("Informe a nova data e o novo horário da aula.")
    }
}
