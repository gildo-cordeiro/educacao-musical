package br.com.escolamusica.api.enrollments

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.ScheduleTestData
import br.com.escolamusica.api.ScheduleTestData.unique
import br.com.escolamusica.api.shared.time.TimeConfig
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.get
import org.springframework.test.web.servlet.post
import java.math.BigDecimal
import java.time.LocalDate
import java.time.YearMonth
import java.time.ZoneId
import java.util.UUID

class FeeReadjustmentTest : ApiTestBase() {

    private val thisMonth = YearMonth.from(LocalDate.now(ZoneId.of(TimeConfig.SCHOOL_ZONE)))

    private inner class World {
        val school = jdbc.sql("select id from schools where name = :name").param("name", ScheduleTestData.SCHOOL_A).query(Long::class.java).single()
        val plan = ScheduleTestData.plan(jdbc, unique("Plano"), 1)
        val instrument = ScheduleTestData.instrument(jdbc)
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val enrollment = enroll(60)

        fun enroll(fee: Int): Long {
            val student = ScheduleTestData.student(jdbc, unique("Aluno"))
            return jdbc.sql(
                """
                insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, start_date, due_day, school_id)
                values (:student, :instrument, :teacher, :plan, :fee, current_date, 10, :school) returning id
                """,
            )
                .param("student", student).param("instrument", instrument).param("teacher", teacher)
                .param("plan", plan).param("fee", fee).param("school", school)
                .query(Long::class.java).single()
        }

        fun invoice(enrollment: Long, month: YearMonth, amount: Int = 60): Long {
            jdbc.sql("delete from invoices where enrollment_id = :e and reference_month = :m").param("e", enrollment).param("m", month.atDay(1)).update()
            return jdbc.sql(
                "insert into invoices (enrollment_id, reference_month, due_date, amount) values (:e, :m, :due, :amount) returning id",
            )
                .param("e", enrollment).param("m", month.atDay(1)).param("due", month.atDay(15)).param("amount", amount)
                .query(Long::class.java).single()
        }
    }

    private fun amountOf(invoice: Long): BigDecimal =
        jdbc.sql("select amount from invoices where id = :id").param("id", invoice).query(BigDecimal::class.java).single()

    private fun feeOf(enrollment: Long): BigDecimal =
        jdbc.sql("select monthly_fee from enrollments where id = :id").param("id", enrollment).query(BigDecimal::class.java).single()

    private fun readjust(user: UUID, from: YearMonth, vararg ids: Long, preview: Boolean = false): ResultActionsDsl =
        mockMvc.post("/enrollments/fee-readjustment" + if (preview) "/preview" else "") {
            header("Authorization", "Bearer ${token(sub = user)}")
            contentType = MediaType.APPLICATION_JSON
            content = """{"fromMonth":"$from","enrollmentIds":${ids.toList()}}"""
        }

    @Test
    fun `the owner sees the active enrollments whose fee differs from the plan`() {
        val w = World()
        val same = w.enroll(100)
        mockMvc.get("/enrollments/fee-differences") { header("Authorization", "Bearer ${token(sub = OWNER)}") }.andExpect {
            status { isOk() }
            jsonPath("$.differences[?(@.enrollmentId == ${w.enrollment})].currentFee") { value(60.0) }
            jsonPath("$.differences[?(@.enrollmentId == ${w.enrollment})].planFee") { value(100.0) }
            jsonPath("$.differences[?(@.enrollmentId == $same)]") { isEmpty() }
        }
    }

    @Test
    fun `a teacher cannot see or apply a readjustment`() {
        val w = World()
        mockMvc.get("/enrollments/fee-differences") { header("Authorization", "Bearer ${token(sub = TEACHER)}") }.andExpect { status { isForbidden() } }
        readjust(TEACHER, thisMonth, w.enrollment).andExpect { status { isForbidden() } }
        readjust(TEACHER, thisMonth, w.enrollment, preview = true).andExpect { status { isForbidden() } }
        check(feeOf(w.enrollment).compareTo(BigDecimal(60)) == 0)
    }

    @Test
    fun `from next month the open invoices before it, paid ones and other months keep their value`() {
        val w = World()
        val overdue = w.invoice(w.enrollment, thisMonth.minusMonths(1))
        val current = w.invoice(w.enrollment, thisMonth)
        val next = w.invoice(w.enrollment, thisMonth.plusMonths(1))
        val later = w.invoice(w.enrollment, thisMonth.plusMonths(2))
        val paid = w.invoice(w.enrollment, thisMonth.plusMonths(3))
        mockMvc.post("/invoices/$paid/payment") {
            header("Authorization", "Bearer ${token(sub = OWNER)}")
            contentType = MediaType.APPLICATION_JSON
            content = """{"paidOn":"${LocalDate.now()}","method":"pix"}"""
        }.andExpect { status { isOk() } }
        val dueOfCurrent = jdbc.sql("select due_date from invoices where id = :id").param("id", current).query(LocalDate::class.java).single()

        readjust(OWNER, thisMonth.plusMonths(1), w.enrollment, preview = true).andExpect {
            status { isOk() }
            jsonPath("$.enrollments") { value(1) }
            jsonPath("$.openInvoices") { value(2) }
            jsonPath("$.paidInvoicesKept") { value(1) }
            jsonPath("$.monthlyBefore") { value(60.0) }
            jsonPath("$.monthlyAfter") { value(100.0) }
        }
        check(feeOf(w.enrollment).compareTo(BigDecimal(60)) == 0)

        readjust(OWNER, thisMonth.plusMonths(1), w.enrollment).andExpect { status { isOk() } }

        check(feeOf(w.enrollment).compareTo(BigDecimal(100)) == 0)
        check(amountOf(overdue).compareTo(BigDecimal(60)) == 0)
        check(amountOf(current).compareTo(BigDecimal(60)) == 0)
        check(jdbc.sql("select due_date from invoices where id = :id").param("id", current).query(LocalDate::class.java).single() == dueOfCurrent)
        check(amountOf(next).compareTo(BigDecimal(100)) == 0)
        check(amountOf(later).compareTo(BigDecimal(100)) == 0)
        check(amountOf(paid).compareTo(BigDecimal(60)) == 0)
    }

    @Test
    fun `from the current month the current open invoice follows the plan too`() {
        val w = World()
        val overdue = w.invoice(w.enrollment, thisMonth.minusMonths(1))
        val current = w.invoice(w.enrollment, thisMonth)
        readjust(OWNER, thisMonth, w.enrollment).andExpect { status { isOk() } }
        check(amountOf(overdue).compareTo(BigDecimal(60)) == 0)
        check(amountOf(current).compareTo(BigDecimal(100)) == 0)
    }

    @Test
    fun `only the chosen enrollments change`() {
        val w = World()
        val other = w.enroll(60)
        val otherInvoice = w.invoice(other, thisMonth.plusMonths(1))
        readjust(OWNER, thisMonth.plusMonths(1), w.enrollment).andExpect { status { isOk() } }
        check(feeOf(other).compareTo(BigDecimal(60)) == 0)
        check(amountOf(otherInvoice).compareTo(BigDecimal(60)) == 0)
    }

    @Test
    fun `an invalid month, an empty choice and a stale list are refused with a clear message`() {
        val w = World()
        readjust(OWNER, thisMonth.plusMonths(2), w.enrollment).andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Escolha o mês atual ou o próximo.") }
        }
        readjust(OWNER, thisMonth.minusMonths(1), w.enrollment).andExpect { status { isBadRequest() } }
        readjust(OWNER, thisMonth).andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Escolha ao menos uma matrícula.") }
        }
        val already = w.enroll(100)
        readjust(OWNER, thisMonth, w.enrollment, already).andExpect {
            status { isUnprocessableEntity() }
            jsonPath("$.message") { value("A lista mudou. Abra o reajuste de novo.") }
        }
        check(feeOf(w.enrollment).compareTo(BigDecimal(60)) == 0)
    }
}
