package br.com.escolamusica.api.enrollments

import java.math.BigDecimal
import java.time.LocalDate
import java.time.LocalTime

enum class EnrollmentStatus(val value: String) {
    ACTIVE("active"),
    ENDED("ended"),
}

data class SaveEnrollment(
    val studentId: Long,
    val instrumentId: Long,
    val teacherId: Long,
    val planId: Long,
    val monthlyFee: BigDecimal,
    val startDate: LocalDate,
    val dueDay: Int,
    val status: EnrollmentStatus,
    val slotIds: List<Long>,
)

data class EnrollmentSlot(
    val id: Long,
    val weekday: Int,
    val startTime: LocalTime,
    val durationMin: Int,
    val roomName: String,
)

data class EnrollmentRow(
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
    val status: EnrollmentStatus,
)

data class EnrollmentDetails(val row: EnrollmentRow, val slots: List<EnrollmentSlot>)
