package br.com.escolamusica.api.enrollments

import java.math.BigDecimal
import java.time.LocalDate

data class FeeDifference(
    val enrollmentId: Long,
    val studentName: String,
    val instrumentName: String,
    val planName: String,
    val classesPerWeek: Int,
    val currentFee: BigDecimal,
    val planFee: BigDecimal,
)

data class OpenInvoiceSnapshot(val enrollmentId: Long, val referenceMonth: LocalDate, val amount: BigDecimal, val dueDate: LocalDate)

data class FeeReadjustmentSummary(
    val enrollments: Int,
    val openInvoices: Int,
    val paidInvoicesKept: Int,
    val monthlyBefore: BigDecimal,
    val monthlyAfter: BigDecimal,
)
