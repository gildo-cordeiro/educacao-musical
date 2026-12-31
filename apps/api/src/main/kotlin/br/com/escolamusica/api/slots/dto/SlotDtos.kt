package br.com.escolamusica.api.slots.dto

import br.com.escolamusica.api.shared.web.BadRequestException
import br.com.escolamusica.api.slots.SaveSlot
import br.com.escolamusica.api.slots.SlotDetails
import br.com.escolamusica.api.slots.SlotKind
import jakarta.validation.constraints.Max
import jakarta.validation.constraints.Min
import jakarta.validation.constraints.Pattern
import jakarta.validation.constraints.Positive
import java.time.LocalTime
import java.time.format.DateTimeParseException

data class SaveSlotRequest(
    @field:Positive(message = "Escolha o professor.")
    val teacherId: Long = 0,
    @field:Positive(message = "Escolha a sala.")
    val roomId: Long = 0,
    @field:Min(value = 0, message = "Escolha o dia da semana.")
    @field:Max(value = 6, message = "Escolha o dia da semana.")
    val weekday: Int = -1,
    @field:Pattern(regexp = "\\d{2}:\\d{2}(:\\d{2})?", message = "Informe o horário de início.")
    val startTime: String = "",
    @field:Min(value = 15, message = "A aula precisa durar pelo menos 15 minutos.")
    @field:Max(value = 480, message = "A aula pode durar no máximo 8 horas.")
    val durationMin: Int? = null,
    @field:Pattern(regexp = "individual|group", message = "Escolha se o horário é individual ou em grupo.")
    val kind: String = "",
    @field:Min(value = 1, message = "O horário precisa de pelo menos 1 vaga.")
    val capacity: Int = 0,
    val active: Boolean = true,
) {
    fun toCommand() = SaveSlot(
        teacherId = teacherId,
        roomId = roomId,
        weekday = weekday,
        startTime = try {
            LocalTime.parse(startTime)
        } catch (e: DateTimeParseException) {
            throw BadRequestException("Informe o horário de início.")
        },
        durationMin = durationMin,
        kind = SlotKind.entries.first { it.value == kind },
        capacity = capacity,
        active = active,
    )
}

data class SlotIdResponse(val id: Long)

data class SlotStudentResponse(val enrollmentId: Long, val studentId: Long, val studentName: String, val instrumentName: String)

data class SlotResponse(
    val id: Long,
    val teacherId: Long,
    val teacherName: String,
    val roomId: Long,
    val roomName: String,
    val weekday: Int,
    val startTime: LocalTime,
    val durationMin: Int,
    val kind: String,
    val capacity: Int,
    val active: Boolean,
    val students: List<SlotStudentResponse>,
)

data class SlotListResponse(val slots: List<SlotResponse>)

fun SlotDetails.toResponse() = SlotResponse(
    id = row.id,
    teacherId = row.teacherId,
    teacherName = row.teacherName,
    roomId = row.roomId,
    roomName = row.roomName,
    weekday = row.weekday,
    startTime = row.startTime,
    durationMin = row.durationMin,
    kind = row.kind.value,
    capacity = row.capacity,
    active = row.active,
    students = students.map { SlotStudentResponse(it.enrollmentId, it.studentId, it.studentName, it.instrumentName) },
)
