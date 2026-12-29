package br.com.escolamusica.api.invoices

import java.math.BigDecimal
import java.time.LocalDate

enum class PaymentMethod(val value: String) {
    PIX("pix"),
    CASH("cash"),
    CARD("card"),
}

enum class InvoiceStatus(val value: String) {
    OVERDUE("overdue"),
    DUE_SOON("due_soon"),
    OPEN("open"),
    PAID("paid"),
}

data class Invoice(
    val id: Long,
    val referenceMonth: LocalDate,
    val dueDate: LocalDate,
    val amount: BigDecimal,
    val paid: Boolean,
    val paidOn: LocalDate?,
    val paymentMethod: PaymentMethod?,
    val cardFee: BigDecimal,
    val payoutAmount: BigDecimal?,
    val studentName: String,
    val studentPhone: String?,
    val guardianName: String?,
    val guardianPhone: String?,
    val instrumentName: String,
) {
    fun statusOn(today: LocalDate): InvoiceStatus = InvoiceRules.statusOn(paid, dueDate, today)

    val schoolNet: BigDecimal? get() = if (paid) InvoiceRules.schoolNet(amount, cardFee, payoutAmount) else null
}

data class EnrollmentToBill(val id: Long, val dueDay: Int, val startDate: LocalDate, val billingStart: LocalDate, val monthlyFee: BigDecimal)
