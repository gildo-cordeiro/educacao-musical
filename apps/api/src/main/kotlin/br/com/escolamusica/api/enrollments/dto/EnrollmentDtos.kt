package br.com.escolamusica.api.enrollments.dto

import br.com.escolamusica.api.enrollments.EnrollmentDetails
import br.com.escolamusica.api.enrollments.EnrollmentStatus
import br.com.escolamusica.api.enrollments.SaveEnrollment
import br.com.escolamusica.api.shared.web.BadRequestException
import jakarta.validation.constraints.DecimalMin
import jakarta.validation.constraints.Max
import jakarta.validation.constraints.Min
import jakarta.validation.constraints.Pattern
import jakarta.validation.constraints.Positive
import java.math.BigDecimal
import java.time.LocalDate
import java.time.LocalTime
import java.time.format.DateTimeParseException

data class SaveEnrollmentRequest(
    @field:Positive(message = "Escolha o aluno.")
    val studentId: Long = 0,
    @field:Positive(message = "Escolha o instrumento.")
    val instrumentId: Long = 0,
    @field:Positive(message = "Escolha o professor.")
    val teacherId: Long = 0,
    @field:Positive(message = "Escolha o plano.")
    val planId: Long = 0,
    @field:DecimalMin(value = "0.01", message = "A mensalidade precisa ser maior que zero.")
    val monthlyFee: BigDecimal = BigDecimal.ZERO,
    @field:Pattern(regexp = "\\d{4}-\\d{2}-\\d{2}", message = "Informe a data de início.")
    val startDate: String = "",
    @field:Min(value = 1, message = "O dia de vencimento vai de 1 a 31.")
    @field:Max(value = 31, message = "O dia de vencimento vai de 1 a 31.")
    val dueDay: Int = 0,
    @field:Pattern(regexp = "active|ended", message = "Informe se a matrícula está ativa ou encerrada.")
    val status: String = "",
    val slotIds: List<Long> = emptyList(),
) {
    fun toCommand() = SaveEnrollment(
        studentId = studentId,
        instrumentId = instrumentId,
        teacherId = teacherId,
        planId = planId,
        monthlyFee = monthlyFee,
        startDate = try {
            LocalDate.parse(startDate)
        } catch (e: DateTimeParseException) {
            throw BadRequestException("Informe a data de início.")
        },
        dueDay = dueDay,
        status = EnrollmentStatus.entries.first { it.value == status },
        slotIds = slotIds,
    )
}

data class EnrollmentIdResponse(val id: Long)

data class EnrollmentSlotResponse(val id: Long, val weekday: Int, val startTime: LocalTime, val durationMin: Int, val roomName: String)

data class EnrollmentResponse(
    val id: Long,
    val studentId: Long,
    val studentName: String,
    val instrumentId: Long,
    val instrumentName: String,
    val teacherId: Long,
    val teacherName: String,
    val planId: Long,
    val planName: String,
    val classesPerWeek: Int,
    val monthlyFee: BigDecimal?,
    val startDate: LocalDate,
    val dueDay: Int,
    val status: String,
    val slots: List<EnrollmentSlotResponse>,
)

data class EnrollmentListResponse(val enrollments: List<EnrollmentResponse>)

fun EnrollmentDetails.toResponse() = EnrollmentResponse(
    id = row.id,
    studentId = row.studentId,
    studentName = row.studentName,
    instrumentId = row.instrumentId,
    instrumentName = row.instrumentName,
    teacherId = row.teacherId,
    teacherName = row.teacherName,
    planId = row.planId,
    planName = row.planName,
    classesPerWeek = row.classesPerWeek,
    monthlyFee = row.monthlyFee,
    startDate = row.startDate,
    dueDay = row.dueDay,
    status = row.status.value,
    slots = slots.map { EnrollmentSlotResponse(it.id, it.weekday, it.startTime, it.durationMin, it.roomName) },
)
