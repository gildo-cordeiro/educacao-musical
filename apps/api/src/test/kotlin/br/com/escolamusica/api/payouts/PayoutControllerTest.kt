package br.com.escolamusica.api.payouts

import br.com.escolamusica.api.shared.time.TimeConfig
import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.BillingTestData
import br.com.escolamusica.api.ScheduleTestData
import org.junit.jupiter.api.AfterEach
import org.junit.jupiter.api.Test
import com.jayway.jsonpath.JsonPath
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.delete
import org.springframework.test.web.servlet.get
import org.springframework.test.web.servlet.post
import org.springframework.test.web.servlet.put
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

    @AfterEach
    fun cleanPermissions() {
        jdbc.sql("delete from teacher_permissions").update()
    }

    private fun withoutPayoutsOfTeachers() {
        jdbc.sql("delete from payouts where teacher_id in (:a, :b)")
            .param("a", ScheduleTestData.teacherOf(jdbc, TEACHER))
            .param("b", ScheduleTestData.teacherOf(jdbc, OTHER_TEACHER))
            .update()
    }

    private fun mine(user: UUID) = mockMvc.get("/payouts/mine?month=$month") {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    private fun setPermission(key: String, enabled: Boolean) = mockMvc.put("/permissions/teachers/$key") {
        header("Authorization", "Bearer ${token(sub = OWNER)}")
        contentType = MediaType.APPLICATION_JSON
        content = """{"enabled":$enabled}"""
    }

    private fun payoutOf(user: UUID, student: String, fee: Int): Long {
        val school = jdbc.sql("select id from schools where name = 'Educação Musical'").query(Long::class.java).single()
        val teacher = ScheduleTestData.teacherOf(jdbc, user)
        val studentId = ScheduleTestData.student(jdbc, student)
        val enrollment = jdbc.sql(
            """
            insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, start_date, due_day, school_id)
            values (:student, (select id from instruments where school_id = :school limit 1), :teacher,
                    (select id from plans where school_id = :school limit 1), :fee, current_date, 10, :school)
            returning id
            """,
        ).param("student", studentId).param("teacher", teacher).param("fee", fee).param("school", school).query(Long::class.java).single()
        val invoice = BillingTestData.invoiceOf(jdbc, enrollment)
        jdbc.sql("update invoices set status = 'paid', paid_on = current_date, payment_method = 'pix' where id = :i").param("i", invoice).update()
        return jdbc.sql("select id from payouts where invoice_id = :i").param("i", invoice).query(Long::class.java).single()
    }

    @Test
    fun `a teacher sees only totals of their own payouts, never one student's amount`() {
        withoutPayoutsOfTeachers()
        val first = payoutOf(TEACHER, "Meu Repasse Um", 200)
        payoutOf(TEACHER, "Meu Repasse Dois", 300)
        payoutOf(OTHER_TEACHER, "Repasse De Outra", 1000)
        markPaid(OWNER, """{"ids":[$first],"paidOn":"$today"}""").andExpect { status { isOk() } }
        mine(TEACHER).andExpect {
            status { isOk() }
            jsonPath("$.received") { value(100.0) }
            jsonPath("$.receivedCount") { value(1) }
            jsonPath("$.toReceive") { value(150.0) }
            jsonPath("$.toReceiveCount") { value(1) }
            jsonPath("$.groups[?(@.status == 'paid')].paidOn") { value(today.toString()) }
            jsonPath("$.details") { doesNotExist() }
        }
        mine(OTHER_TEACHER).andExpect { jsonPath("$.toReceive") { value(500.0) } }
    }

    @Test
    fun `the per student view shows only the teacher's own students once released`() {
        withoutPayoutsOfTeachers()
        payoutOf(TEACHER, "Aluno Detalhe", 200)
        payoutOf(OTHER_TEACHER, "Aluno De Outra", 400)
        setPermission("payouts_per_student", true).andExpect { status { isOk() } }
        mine(TEACHER).andExpect {
            jsonPath("$.details.length()") { value(1) }
            jsonPath("$.details[0].studentName") { value("Aluno Detalhe") }
            jsonPath("$.details[0].amount") { value(100.0) }
        }
    }

    @Test
    fun `turning own payouts off closes the screen, and an owner has none`() {
        payoutOf(TEACHER, "Aluno Fechado", 200)
        setPermission("own_payouts", false).andExpect { status { isOk() } }
        mine(TEACHER).andExpect {
            status { isForbidden() }
            jsonPath("$.message") { value("O administrador não liberou isso para o seu perfil.") }
        }
        mine(OWNER).andExpect { status { isForbidden() } }
    }

    @Test
    fun `a teacher reads the payouts of the others only as totals until per student is released, and never a pix key`() {
        withoutPayoutsOfTeachers()
        val own = ScheduleTestData.teacherOf(jdbc, TEACHER)
        val other = ScheduleTestData.teacherOf(jdbc, OTHER_TEACHER)
        jdbc.sql("update teachers set pix_key = 'pix-secreta-da-outra' where id = :id").param("id", other).update()
        val firstOwn = payoutOf(TEACHER, "Total Um", 200)
        val secondOwn = payoutOf(TEACHER, "Total Dois", 300)
        payoutOf(OTHER_TEACHER, "Total Da Outra", 1000)

        list(TEACHER).andExpect {
            status { isForbidden() }
            jsonPath("$.message") { value("O administrador não liberou isso para o seu perfil.") }
        }

        setPermission("payouts_view_others", true).andExpect { status { isOk() } }
        val grouped = list(TEACHER).andExpect { status { isOk() } }.andReturn().response.contentAsString
        check(JsonPath.read<List<Any>>(grouped, "$.payouts[?(@.teacherId == $own)]").size == 1) { grouped }
        check(JsonPath.read<List<Number>>(grouped, "$.payouts[?(@.teacherId == $own)].amount").single().toDouble() == 250.0) { grouped }
        check(JsonPath.read<List<String>>(grouped, "$.payouts[?(@.teacherId == $own)].studentName").single() == "2 repasses") { grouped }
        check(JsonPath.read<List<Number>>(grouped, "$.payouts[?(@.teacherId == $other)].amount").single().toDouble() == 500.0) { grouped }
        check(JsonPath.read<List<Number>>(grouped, "$.payouts[*].id").all { it.toLong() < 0 }) { grouped }
        check(!grouped.contains("Total Um") && !grouped.contains("Total Da Outra") && !grouped.contains("pix-secreta-da-outra")) { grouped }

        setPermission("payouts_per_student", true).andExpect { status { isOk() } }
        val detailed = list(TEACHER).andExpect { status { isOk() } }.andReturn().response.contentAsString
        check(JsonPath.read<List<String>>(detailed, "$.payouts[?(@.teacherId == $other)].studentName") == listOf("Total Da Outra")) { detailed }
        check(JsonPath.read<List<Number>>(detailed, "$.payouts[?(@.teacherId == $own)].id").map { it.toLong() }.toSet() == setOf(firstOwn, secondOwn)) { detailed }
        check(!detailed.contains("pix-secreta-da-outra")) { detailed }

        markPaid(TEACHER, """{"ids":[$firstOwn],"paidOn":"$today"}""").andExpect { status { isForbidden() } }
        undo(TEACHER, firstOwn).andExpect { status { isForbidden() } }
        check(jdbc.sql("select status from payouts where id = :i").param("i", firstOwn).query(String::class.java).single() == "pending")
    }
}
