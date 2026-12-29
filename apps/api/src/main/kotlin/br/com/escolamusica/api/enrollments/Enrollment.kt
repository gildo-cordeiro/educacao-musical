package br.com.escolamusica.api.enrollments

import java.math.BigDecimal
import java.time.LocalDate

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
