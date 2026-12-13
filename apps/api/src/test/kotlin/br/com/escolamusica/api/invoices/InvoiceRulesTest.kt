package br.com.escolamusica.api.invoices

import org.junit.jupiter.api.Test
import java.math.BigDecimal
import java.time.LocalDate
import kotlin.test.assertEquals

class InvoiceRulesTest {

    @Test
    fun `the school keeps the amount minus the card fee and the teacher payout`() {
        assertEquals(0, BigDecimal("96.50").compareTo(InvoiceRules.schoolNet(BigDecimal("200"), BigDecimal("3.50"), BigDecimal("100"))))
        assertEquals(0, BigDecimal("150").compareTo(InvoiceRules.schoolNet(BigDecimal("150"), BigDecimal.ZERO, null)))
    }

    private val march = LocalDate.of(2027, 3, 1)

    @Test
    fun `the due day falls in the month`() {
        assertEquals(LocalDate.of(2027, 3, 10), InvoiceRules.dueDate(march, 10, LocalDate.of(2026, 1, 5)))
    }

    @Test
    fun `a due day past the end of the month becomes the last day`() {
        assertEquals(LocalDate.of(2027, 2, 28), InvoiceRules.dueDate(LocalDate.of(2027, 2, 1), 31, LocalDate.of(2026, 1, 5)))
        assertEquals(LocalDate.of(2028, 2, 29), InvoiceRules.dueDate(LocalDate.of(2028, 2, 1), 30, LocalDate.of(2026, 1, 5)))
    }

    @Test
    fun `the first invoice never falls due before the student starts`() {
        assertEquals(LocalDate.of(2027, 3, 20), InvoiceRules.dueDate(march, 10, LocalDate.of(2027, 3, 20)))
    }

    @Test
    fun `billing starts in the month of the later of start and registration`() {
        assertEquals(march, InvoiceRules.firstBillingMonth(LocalDate.of(2027, 3, 28)))
    }

    @Test
    fun `status follows the due date`() {
        val today = LocalDate.of(2027, 3, 10)
        assertEquals(InvoiceStatus.PAID, InvoiceRules.statusOn(true, today.minusDays(30), today))
        assertEquals(InvoiceStatus.OVERDUE, InvoiceRules.statusOn(false, today.minusDays(1), today))
        assertEquals(InvoiceStatus.DUE_SOON, InvoiceRules.statusOn(false, today, today))
        assertEquals(InvoiceStatus.DUE_SOON, InvoiceRules.statusOn(false, today.plusDays(5), today))
        assertEquals(InvoiceStatus.OPEN, InvoiceRules.statusOn(false, today.plusDays(6), today))
    }
}
