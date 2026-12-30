package br.com.escolamusica.api.payouts

import br.com.escolamusica.api.shared.time.TimeConfig
import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.BillingTestData
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.delete
import org.springframework.test.web.servlet.get
import org.springframework.test.web.servlet.post
import java.time.LocalDate
import java.time.ZoneId
import java.util.UUID

class PayoutControllerTest : ApiTestBase() {

    private val today = LocalDate.now(ZoneId.of(TimeConfig.SCHOOL_ZONE))
    private val month = today.toString().substring(0, 7)

    private fun list(user: UUID) = mockMvc.get("/payouts?month=$month") {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    private fun markPaid(user: UUID, body: String) = mockMvc.post("/payouts/paid") {
        header("Authorization", "Bearer ${token(sub = user)}")
        contentType = MediaType.APPLICATION_JSON
        content = body
    }

    private fun undo(user: UUID, id: Long) = mockMvc.delete("/payouts/$id/payment") {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    private fun paidInvoicePayout(student: String): Long {
        val invoice = BillingTestData.invoiceOf(jdbc, BillingTestData.enrollment(jdbc, student, fee = 300))
        jdbc.sql("update invoices set status = 'paid', paid_on = current_date, payment_method = 'pix' where id = :i").param("i", invoice).update()
        return jdbc.sql("select id from payouts where invoice_id = :i").param("i", invoice).query(Long::class.java).single()
    }

    @Test
    fun `the owner lists the month's payouts with the teacher, student and instrument`() {
        val payout = paidInvoicePayout("Repasse Lista")
        list(OWNER).andExpect {
            status { isOk() }
            jsonPath("$.payouts[?(@.id == $payout)].amount") { value(150.0) }
            jsonPath("$.payouts[?(@.id == $payout)].status") { value("pending") }
            jsonPath("$.payouts[?(@.id == $payout)].teacherName") { value("Prof Cobrança") }
            jsonPath("$.payouts[?(@.id == $payout)].studentName") { value("Repasse Lista") }
        }
    }

    @Test
    fun `marking payouts as paid keeps the first date of an already paid one`() {
        val first = paidInvoicePayout("Repasse Marca Um")
        val second = paidInvoicePayout("Repasse Marca Dois")
        markPaid(OWNER, """{"ids":[$first],"paidOn":"${today.minusDays(2)}"}""").andExpect { jsonPath("$.marked") { value(1) } }
        markPaid(OWNER, """{"ids":[$first,$second],"paidOn":"$today"}""").andExpect { jsonPath("$.marked") { value(1) } }
        check(jdbc.sql("select paid_on from payouts where id = :i").param("i", first).query(LocalDate::class.java).single() == today.minusDays(2))
    }

    @Test
    fun `a future date or an empty list is refused`() {
        val payout = paidInvoicePayout("Repasse Data")
        markPaid(OWNER, """{"ids":[$payout],"paidOn":"${today.plusDays(1)}"}""").andExpect {
            status { isUnprocessableEntity() }
            jsonPath("$.message") { value("A data do pagamento não pode ser no futuro.") }
        }
        markPaid(OWNER, """{"ids":[],"paidOn":"$today"}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Escolha os repasses a marcar como pagos.") }
        }
        markPaid(OWNER, """{"ids":[$payout]}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Informe a data do pagamento.") }
        }
    }

    @Test
    fun `undoing a paid payout makes it pending, and removes it once its invoice is unpaid`() {
        val payout = paidInvoicePayout("Repasse Desfaz")
        markPaid(OWNER, """{"ids":[$payout],"paidOn":"$today"}""").andExpect { status { isOk() } }
        undo(OWNER, payout).andExpect { status { isNoContent() } }
        check(jdbc.sql("select status from payouts where id = :i").param("i", payout).query(String::class.java).single() == "pending")

        markPaid(OWNER, """{"ids":[$payout],"paidOn":"$today"}""").andExpect { status { isOk() } }
        jdbc.sql("update invoices set status = 'open', paid_on = null, payment_method = null where id = (select invoice_id from payouts where id = :i)")
            .param("i", payout).update()
        undo(OWNER, payout).andExpect { status { isNoContent() } }
        check(jdbc.sql("select count(*) from payouts where id = :i").param("i", payout).query(Long::class.java).single() == 0L)
    }

    @Test
    fun `a teacher gets 403 on every endpoint`() {
        val payout = paidInvoicePayout("Repasse Professor")
        for (teacher in listOf(TEACHER, OTHER_TEACHER)) {
            list(teacher).andExpect { status { isForbidden() } }
            markPaid(teacher, """{"ids":[$payout],"paidOn":"$today"}""").andExpect { status { isForbidden() } }
            undo(teacher, payout).andExpect { status { isForbidden() } }
        }
        check(jdbc.sql("select status from payouts where id = :i").param("i", payout).query(String::class.java).single() == "pending")
    }

    @Test
    fun `the owner of another school sees and changes nothing`() {
        val payout = paidInvoicePayout("Repasse Escola A")
        list(OWNER_B).andExpect { jsonPath("$.payouts[?(@.id == $payout)]") { isEmpty() } }
        markPaid(OWNER_B, """{"ids":[$payout],"paidOn":"$today"}""").andExpect { jsonPath("$.marked") { value(0) } }
        undo(OWNER_B, payout).andExpect {
            status { isNotFound() }
            jsonPath("$.message") { value("Repasse não encontrado.") }
        }
        check(jdbc.sql("select status from payouts where id = :i").param("i", payout).query(String::class.java).single() == "pending")
    }
}
