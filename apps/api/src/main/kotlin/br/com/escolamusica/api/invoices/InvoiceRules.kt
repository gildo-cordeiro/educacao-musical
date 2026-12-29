package br.com.escolamusica.api.invoices

import java.math.BigDecimal
import java.time.LocalDate

object InvoiceRules {

    const val DUE_SOON_DAYS = 5L

    fun firstBillingMonth(billingStart: LocalDate): LocalDate = billingStart.withDayOfMonth(1)

    fun dueDate(month: LocalDate, dueDay: Int, startDate: LocalDate): LocalDate {
        val inMonth = minOf(month.plusDays(dueDay - 1L), month.withDayOfMonth(month.lengthOfMonth()))
        return maxOf(inMonth, startDate)
    }

    fun schoolNet(amount: BigDecimal, cardFee: BigDecimal, payoutAmount: BigDecimal?): BigDecimal =
        amount - cardFee - (payoutAmount ?: BigDecimal.ZERO)

    fun statusOn(paid: Boolean, dueDate: LocalDate, today: LocalDate): InvoiceStatus = when {
        paid -> InvoiceStatus.PAID
        dueDate.isBefore(today) -> InvoiceStatus.OVERDUE
        !dueDate.isAfter(today.plusDays(DUE_SOON_DAYS)) -> InvoiceStatus.DUE_SOON
        else -> InvoiceStatus.OPEN
    }
}
