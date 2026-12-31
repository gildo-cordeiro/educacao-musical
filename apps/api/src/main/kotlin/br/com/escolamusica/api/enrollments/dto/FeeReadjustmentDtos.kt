package br.com.escolamusica.api.enrollments.dto

import br.com.escolamusica.api.enrollments.FeeDifference
import br.com.escolamusica.api.enrollments.FeeReadjustmentSummary
import br.com.escolamusica.api.shared.web.BadRequestException
import jakarta.validation.constraints.Pattern
import java.math.BigDecimal
import java.time.YearMonth
import java.time.format.DateTimeParseException

data class ReadjustFeesRequest(
    @field:Pattern(regexp = "\\d{4}-\\d{2}", message = "Escolha o mês.")
    val fromMonth: String = "",
    val enrollmentIds: List<Long> = emptyList(),
) {
    fun month(): YearMonth = try {
        YearMonth.parse(fromMonth)
    } catch (e: DateTimeParseException) {
        throw BadRequestException("Escolha o mês.")
    }
}

data class FeeDifferenceResponse(
    val enrollmentId: Long,
    val studentName: String,
    val instrumentName: String,
    val planName: String,
    val classesPerWeek: Int,
    val currentFee: BigDecimal,
    val planFee: BigDecimal,
)

data class FeeDifferenceListResponse(val differences: List<FeeDifferenceResponse>)

data class FeeReadjustmentResponse(
    val enrollments: Int,
    val openInvoices: Int,
    val paidInvoicesKept: Int,
    val monthlyBefore: BigDecimal,
    val monthlyAfter: BigDecimal,
)

fun FeeDifference.toResponse() = FeeDifferenceResponse(enrollmentId, studentName, instrumentName, planName, classesPerWeek, currentFee, planFee)

fun FeeReadjustmentSummary.toResponse() = FeeReadjustmentResponse(enrollments, openInvoices, paidInvoicesKept, monthlyBefore, monthlyAfter)
