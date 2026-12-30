package br.com.escolamusica.api.invoices

import br.com.escolamusica.api.shared.time.TimeConfig
import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.BillingTestData
import br.com.escolamusica.api.shared.security.UserToken
import com.jayway.jsonpath.JsonPath
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.delete
import org.springframework.test.web.servlet.get
import org.springframework.test.web.servlet.post
import java.time.LocalDate
import java.time.ZoneId
import java.util.UUID

class InvoiceControllerTest : ApiTestBase() {

    private val today = LocalDate.now(ZoneId.of(TimeConfig.SCHOOL_ZONE))

    private fun list(user: UUID, month: String, role: String? = null) = mockMvc.get("/invoices?month=$month") {
        header("Authorization", "Bearer ${token(sub = user)}")
        if (role != null) header(UserToken.ROLE_HEADER, role)
    }

    private fun generate(user: UUID, month: String) = mockMvc.post("/invoices/generate?month=$month") {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    private fun pay(user: UUID, id: Long, body: String): ResultActionsDsl = mockMvc.post("/invoices/$id/payment") {
        header("Authorization", "Bearer ${token(sub = user)}")
        contentType = MediaType.APPLICATION_JSON
        content = body
    }

    private fun undo(user: UUID, id: Long) = mockMvc.delete("/invoices/$id/payment") {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    @Test
    fun `generating a month creates one invoice per active enrollment and is repeatable`() {
        val enrollment = BillingTestData.enrollment(jdbc, "Gera Mensal")
        generate(OWNER, "2041-03").andExpect {
            status { isOk() }
            jsonPath("$.created") { isNumber() }
        }
        generate(OWNER, "2041-03").andExpect { jsonPath("$.created") { value(0) } }
        list(OWNER, "2041-03").andExpect {
            status { isOk() }
            jsonPath("$.invoices[?(@.studentName == 'Gera Mensal')].amount") { value(200.0) }
            jsonPath("$.invoices[?(@.studentName == 'Gera Mensal')].dueDate") { value("2041-03-10") }
            jsonPath("$.invoices[?(@.studentName == 'Gera Mensal')].status") { value("open") }
        }
        check(jdbc.sql("select count(*) from invoices where enrollment_id = :e and reference_month = '2041-03-01'")
            .param("e", enrollment).query(Long::class.java).single() == 1L)
    }

    @Test
    fun `a month before billing starts gets no invoice`() {
        BillingTestData.enrollment(jdbc, "Antes Do Início")
        generate(OWNER, "2020-01").andExpect { jsonPath("$.created") { value(0) } }
        list(OWNER, "2020-01").andExpect { jsonPath("$.invoices[?(@.studentName == 'Antes Do Início')]") { isEmpty() } }
    }

    @Test
    fun `the first invoice exists as soon as the enrollment is saved, never due before it starts`() {
        val enrollment = BillingTestData.enrollment(jdbc, "Primeira Cheia", fee = 300, dueDay = 1)
        val due = jdbc.sql("select due_date from invoices where enrollment_id = :e").param("e", enrollment)
            .query(LocalDate::class.java).single()
        check(!due.isBefore(today))
    }

    @Test
    fun `recording a payment pays the invoice and creates the payout on the full amount`() {
        val invoice = BillingTestData.invoiceOf(jdbc, BillingTestData.enrollment(jdbc, "Paga Pix", fee = 200))
        pay(OWNER, invoice, """{"paidOn":"$today","method":"card","cardFee":3.5}""").andExpect { status { isNoContent() } }
        check(jdbc.sql("select amount from payouts where invoice_id = :i").param("i", invoice).query(Double::class.java).single() == 100.0)
        list(OWNER, today.toString().substring(0, 7)).andExpect {
            jsonPath("$.invoices[?(@.id == $invoice)].status") { value("paid") }
            jsonPath("$.invoices[?(@.id == $invoice)].paymentMethod") { value("card") }
            jsonPath("$.invoices[?(@.id == $invoice)].cardFee") { value(3.5) }
            jsonPath("$.invoices[?(@.id == $invoice)].schoolNet") { value(96.5) }
        }
        pay(OWNER, invoice, """{"paidOn":"$today","method":"pix"}""").andExpect {
            status { isConflict() }
            jsonPath("$.message") { value("Essa mensalidade já está paga.") }
        }
    }

    @Test
    fun `a payment is refused with a clear message when its data is wrong`() {
        val invoice = BillingTestData.invoiceOf(jdbc, BillingTestData.enrollment(jdbc, "Paga Errado", fee = 100))
        pay(OWNER, invoice, """{"paidOn":"${today.plusDays(1)}","method":"pix"}""").andExpect {
            status { isUnprocessableEntity() }
            jsonPath("$.message") { value("A data do pagamento não pode ser no futuro.") }
        }
        pay(OWNER, invoice, """{"paidOn":"$today","method":"card","cardFee":100}""").andExpect {
            status { isUnprocessableEntity() }
            jsonPath("$.message") { value("A taxa da maquininha precisa ser menor que a mensalidade.") }
        }
        pay(OWNER, invoice, """{"paidOn":"$today","method":"cash","cardFee":-1}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("A taxa da maquininha não pode ser negativa.") }
        }
        pay(OWNER, invoice, """{"method":"pix"}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Informe a data do pagamento.") }
        }
        pay(OWNER, invoice, """{"paidOn":"$today","method":"boleto"}""").andExpect { status { isBadRequest() } }
        pay(OWNER, invoice, """{"paidOn":"$today","method":"cash","cardFee":5}""").andExpect { status { isNoContent() } }
        check(jdbc.sql("select card_fee from invoices where id = :i").param("i", invoice).query(Double::class.java).single() == 0.0)
    }

    @Test
    fun `undoing a payment reopens the invoice and removes a pending payout`() {
        val invoice = BillingTestData.invoiceOf(jdbc, BillingTestData.enrollment(jdbc, "Desfaz Pagamento"))
        undo(OWNER, invoice).andExpect {
            status { isConflict() }
            jsonPath("$.message") { value("Essa mensalidade não está paga.") }
        }
        pay(OWNER, invoice, """{"paidOn":"$today","method":"pix"}""").andExpect { status { isNoContent() } }
        undo(OWNER, invoice).andExpect {
            status { isOk() }
            jsonPath("$.payoutKept") { value(false) }
        }
        check(jdbc.sql("select count(*) from payouts where invoice_id = :i").param("i", invoice).query(Long::class.java).single() == 0L)
    }

    @Test
    fun `undoing keeps a payout already paid to the teacher`() {
        val invoice = BillingTestData.invoiceOf(jdbc, BillingTestData.enrollment(jdbc, "Desfaz Repasse Pago"))
        pay(OWNER, invoice, """{"paidOn":"$today","method":"pix"}""").andExpect { status { isNoContent() } }
        jdbc.sql("update payouts set status = 'paid', paid_on = current_date where invoice_id = :i").param("i", invoice).update()
        undo(OWNER, invoice).andExpect { jsonPath("$.payoutKept") { value(true) } }
    }

    @Test
    fun `a teacher gets 403 on every endpoint and sees no amount`() {
        val invoice = BillingTestData.invoiceOf(jdbc, BillingTestData.enrollment(jdbc, "Sem Acesso Professor"))
        for (teacher in listOf(TEACHER, OTHER_TEACHER)) {
            list(teacher, "2041-03").andExpect { status { isForbidden() } }
            generate(teacher, "2041-03").andExpect { status { isForbidden() } }
            pay(teacher, invoice, """{"paidOn":"$today","method":"pix"}""").andExpect { status { isForbidden() } }
            undo(teacher, invoice).andExpect { status { isForbidden() } }
        }
        check(jdbc.sql("select status from invoices where id = :i").param("i", invoice).query(String::class.java).single() == "open")
    }

    @Test
    fun `an owner who also teaches is refused when acting as a teacher`() {
        list(OWNER_WHO_TEACHES, "2041-03", role = "teacher").andExpect { status { isForbidden() } }
        list(OWNER_WHO_TEACHES, "2041-03", role = "owner").andExpect { status { isOk() } }
    }

    @Test
    fun `the owner of another school sees and changes nothing`() {
        val invoice = BillingTestData.invoiceOf(jdbc, BillingTestData.enrollment(jdbc, "Escola A Só"))
        list(OWNER_B, today.toString().substring(0, 7)).andExpect {
            status { isOk() }
            jsonPath("$.invoices[?(@.studentName == 'Escola A Só')]") { isEmpty() }
        }
        generate(OWNER_B, today.toString().substring(0, 7)).andExpect { jsonPath("$.created") { value(0) } }
        pay(OWNER_B, invoice, """{"paidOn":"$today","method":"pix"}""").andExpect {
            status { isNotFound() }
            jsonPath("$.message") { value("Mensalidade não encontrada.") }
        }
        undo(OWNER_B, invoice).andExpect { status { isNotFound() } }
    }

    @Test
    fun `a wrong month format is a 400 and no token is a 401`() {
        list(OWNER, "dezembro").andExpect { status { isBadRequest() } }
        mockMvc.get("/invoices?month=2041-03").andExpect { status { isUnauthorized() } }
    }

    @Test
    fun `the owner lists every invoice of one student and no one else does`() {
        val enrollment = BillingTestData.enrollment(jdbc, "Aluno Historico Mensalidades")
        val invoice = BillingTestData.invoiceOf(jdbc, enrollment)
        val student = jdbc.sql("select student_id from enrollments where id = :e").param("e", enrollment).query(Long::class.java).single()
        val path = "/students/$student/invoices"
        val body = mockMvc.get(path) { header("Authorization", "Bearer ${token(sub = OWNER)}") }
            .andExpect { status { isOk() } }.andReturn().response.contentAsString
        val ids = JsonPath.read<List<Number>>(body, "$.invoices[*].id").map { it.toLong() }
        check(ids == listOf(invoice)) { "ids were $ids" }
        for (teacher in listOf(TEACHER, OTHER_TEACHER)) {
            mockMvc.get(path) { header("Authorization", "Bearer ${token(sub = teacher)}") }.andExpect { status { isForbidden() } }
        }
        val other = mockMvc.get(path) { header("Authorization", "Bearer ${token(sub = OWNER_B)}") }
            .andExpect { status { isOk() } }.andReturn().response.contentAsString
        check(JsonPath.read<List<Any>>(other, "$.invoices").isEmpty())
    }
}
