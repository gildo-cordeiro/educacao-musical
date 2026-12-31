package br.com.escolamusica.api.invoices

import br.com.escolamusica.api.shared.time.TimeConfig
import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.BillingTestData
import br.com.escolamusica.api.ScheduleTestData
import br.com.escolamusica.api.shared.security.UserToken
import com.jayway.jsonpath.JsonPath
import org.junit.jupiter.api.AfterEach
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.delete
import org.springframework.test.web.servlet.get
import org.springframework.test.web.servlet.post
import org.springframework.test.web.servlet.put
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

    @AfterEach
    fun cleanPermissions() {
        jdbc.sql("delete from teacher_permissions").update()
    }

    private fun setPermission(key: String, enabled: Boolean) = mockMvc.put("/permissions/teachers/$key") {
        header("Authorization", "Bearer ${token(sub = OWNER)}")
        contentType = MediaType.APPLICATION_JSON
        content = """{"enabled":$enabled}"""
    }

    private fun enrollmentOf(user: UUID, student: String, fee: Int): Long {
        val school = jdbc.sql("select id from schools where name = 'Educação Musical'").query(Long::class.java).single()
        val teacher = ScheduleTestData.teacherOf(jdbc, user)
        val studentId = ScheduleTestData.student(jdbc, student)
        return jdbc.sql(
            """
            insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, start_date, due_day, school_id)
            values (:student, (select id from instruments where school_id = :school limit 1), :teacher,
                    (select id from plans where school_id = :school limit 1), :fee, current_date, 10, :school)
            returning id
            """,
        ).param("student", studentId).param("teacher", teacher).param("fee", fee).param("school", school).query(Long::class.java).single()
    }

    @Test
    fun `a teacher reads only the invoices of their own students once released, without card fee or school figures`() {
        val month = today.toString().substring(0, 7)
        val mine = enrollmentOf(TEACHER, "Mensalidade Da Professora", 200)
        enrollmentOf(OTHER_TEACHER, "Mensalidade Da Outra Professora", 300)
        val invoice = BillingTestData.invoiceOf(jdbc, mine)
        pay(OWNER, invoice, """{"paidOn":"$today","method":"card","cardFee":5}""").andExpect { status { isNoContent() } }

        list(TEACHER, month).andExpect {
            status { isForbidden() }
            jsonPath("$.message") { value("O administrador não liberou isso para o seu perfil.") }
        }

        setPermission("invoices_view", true).andExpect { status { isOk() } }
        val body = list(TEACHER, month).andExpect { status { isOk() } }.andReturn().response.contentAsString
        check(JsonPath.read<List<Number>>(body, "$.invoices[?(@.studentName == 'Mensalidade Da Professora')].amount").single().toDouble() == 200.0) { body }
        check(JsonPath.read<List<String>>(body, "$.invoices[?(@.studentName == 'Mensalidade Da Professora')].status").single() == "paid") { body }
        check(JsonPath.read<List<String>>(body, "$.invoices[?(@.studentName == 'Mensalidade Da Outra Professora')]").isEmpty()) { body }
        check(JsonPath.read<List<Number>>(body, "$.invoices[?(@.studentName == 'Mensalidade Da Professora')].cardFee").single().toDouble() == 0.0) { body }
        check(JsonPath.read<List<Any?>>(body, "$.invoices[?(@.studentName == 'Mensalidade Da Professora')].schoolNet").all { it == null }) { body }

        val ownerBody = list(OWNER, month).andExpect { status { isOk() } }.andReturn().response.contentAsString
        check(JsonPath.read<List<Number>>(ownerBody, "$.invoices[?(@.studentName == 'Mensalidade Da Professora')].cardFee").single().toDouble() == 5.0) { ownerBody }

        generate(TEACHER, month).andExpect { status { isForbidden() } }
        pay(TEACHER, BillingTestData.invoiceOf(jdbc, enrollmentOf(TEACHER, "Mensalidade Aberta", 100)), """{"paidOn":"$today","method":"pix"}""")
            .andExpect { status { isForbidden() } }
        undo(TEACHER, invoice).andExpect { status { isForbidden() } }
        check(jdbc.sql("select status from invoices where id = :i").param("i", invoice).query(String::class.java).single() == "paid")
    }

    @Test
    fun `a teacher reads the invoices of one of their students, and of no one else's`() {
        val mine = enrollmentOf(TEACHER, "Historico Da Professora", 200)
        val others = enrollmentOf(OTHER_TEACHER, "Historico Da Outra", 300)
        val myStudent = jdbc.sql("select student_id from enrollments where id = :e").param("e", mine).query(Long::class.java).single()
        val otherStudent = jdbc.sql("select student_id from enrollments where id = :e").param("e", others).query(Long::class.java).single()
        mockMvc.get("/students/$myStudent/invoices") { header("Authorization", "Bearer ${token(sub = TEACHER)}") }
            .andExpect { status { isForbidden() } }
        setPermission("invoices_view", true).andExpect { status { isOk() } }
        val own = mockMvc.get("/students/$myStudent/invoices") { header("Authorization", "Bearer ${token(sub = TEACHER)}") }
            .andExpect { status { isOk() } }.andReturn().response.contentAsString
        check(JsonPath.read<List<Number>>(own, "$.invoices[*].id").map { it.toLong() } == listOf(BillingTestData.invoiceOf(jdbc, mine))) { own }
        val foreign = mockMvc.get("/students/$otherStudent/invoices") { header("Authorization", "Bearer ${token(sub = TEACHER)}") }
            .andExpect { status { isOk() } }.andReturn().response.contentAsString
        check(JsonPath.read<List<Any>>(foreign, "$.invoices").isEmpty()) { foreign }
    }
}
