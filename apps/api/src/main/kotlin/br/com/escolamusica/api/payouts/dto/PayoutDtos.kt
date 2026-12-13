package br.com.escolamusica.api.payouts.dto

import br.com.escolamusica.api.payouts.Payout
import jakarta.validation.constraints.NotEmpty
import jakarta.validation.constraints.NotNull
import java.math.BigDecimal
import java.time.LocalDate

data class MarkPaidRequest(
    @field:NotEmpty(message = "Escolha os repasses a marcar como pagos.")
    val ids: List<Long>?,
    @field:NotNull(message = "Informe a data do pagamento.")
    val paidOn: LocalDate?,
)

data class MarkedPaidResponse(val marked: Int)

data class PayoutResponse(
    val id: Long,
    val amount: BigDecimal,
    val status: String,
    val paidOn: LocalDate?,
    val teacherId: Long,
    val teacherName: String,
    val teacherPixKey: String?,
    val referenceMonth: LocalDate,
    val studentName: String,
    val instrumentName: String,
)

data class PayoutMonthResponse(val payouts: List<PayoutResponse>)

fun Payout.toResponse() = PayoutResponse(
    id = id,
    amount = amount,
    status = if (paid) "paid" else "pending",
    paidOn = paidOn,
    teacherId = teacherId,
    teacherName = teacherName,
    teacherPixKey = teacherPixKey,
    referenceMonth = referenceMonth,
    studentName = studentName,
    instrumentName = instrumentName,
)
