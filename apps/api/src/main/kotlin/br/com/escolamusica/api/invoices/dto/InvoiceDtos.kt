package br.com.escolamusica.api.invoices.dto

import br.com.escolamusica.api.invoices.Invoice
import br.com.escolamusica.api.invoices.InvoiceMonth
import br.com.escolamusica.api.invoices.PaymentMethod
import jakarta.validation.constraints.DecimalMin
import jakarta.validation.constraints.Digits
import jakarta.validation.constraints.NotNull
import jakarta.validation.constraints.Pattern
import java.math.BigDecimal
import java.time.LocalDate

data class RecordPaymentRequest(
    @field:NotNull(message = "Informe a data do pagamento.")
    val paidOn: LocalDate?,
    @field:NotNull(message = "Informe a forma de pagamento.")
    @field:Pattern(regexp = "pix|cash|card", message = "Escolha Pix, dinheiro ou cartão.")
    val method: String?,
    @field:DecimalMin(value = "0", message = "A taxa da maquininha não pode ser negativa.")
    @field:Digits(integer = 8, fraction = 2, message = "A taxa da maquininha precisa ter no máximo duas casas decimais.")
    val cardFee: BigDecimal? = null,
)

fun RecordPaymentRequest.paymentMethod() = PaymentMethod.entries.first { it.value == method }

data class InvoiceResponse(
    val id: Long,
    val referenceMonth: LocalDate,
    val dueDate: LocalDate,
    val amount: BigDecimal,
    val status: String,
    val paidOn: LocalDate?,
    val paymentMethod: String?,
    val cardFee: BigDecimal,
    val schoolNet: BigDecimal?,
    val studentName: String,
    val studentPhone: String?,
    val guardianName: String?,
    val guardianPhone: String?,
    val instrumentName: String,
)

data class InvoiceMonthResponse(val invoices: List<InvoiceResponse>)

data class GeneratedResponse(val created: Int)

data class UndoPaymentResponse(val payoutKept: Boolean)

fun Invoice.toResponse(today: LocalDate, withSchoolFigures: Boolean = true) = InvoiceResponse(
    id = id,
    referenceMonth = referenceMonth,
    dueDate = dueDate,
    amount = amount,
    status = statusOn(today).value,
    paidOn = paidOn,
    paymentMethod = paymentMethod?.value,
    cardFee = if (withSchoolFigures) cardFee else BigDecimal.ZERO,
    schoolNet = if (withSchoolFigures) schoolNet else null,
    studentName = studentName,
    studentPhone = studentPhone,
    guardianName = guardianName,
    guardianPhone = guardianPhone,
    instrumentName = instrumentName,
)

fun InvoiceMonth.toResponse() = InvoiceMonthResponse(invoices.map { it.toResponse(today, withSchoolFigures) })
