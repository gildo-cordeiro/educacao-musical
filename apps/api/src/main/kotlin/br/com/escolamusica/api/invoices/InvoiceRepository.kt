package br.com.escolamusica.api.invoices

import br.com.escolamusica.api.shared.database.ServiceSql
import br.com.escolamusica.api.shared.database.SqlSession
import br.com.escolamusica.api.shared.database.UserSql
import org.springframework.stereotype.Repository
import java.math.BigDecimal
import java.sql.ResultSet
import java.sql.Types
import java.time.LocalDate

@Repository
class InvoiceRepository {

    fun activeEnrollments(sql: UserSql, schoolId: Long): List<EnrollmentToBill> =
        sql.sql("$ENROLLMENTS and school_id = :school")
            .param("school", schoolId)
            .query { rs, _ -> enrollment(rs) }
            .list()

    fun activeEnrollmentsOfAllSchools(sql: ServiceSql): List<EnrollmentToBill> =
        sql.sql(ENROLLMENTS).query { rs, _ -> enrollment(rs) }.list()

    fun insertIfAbsent(sql: SqlSession, enrollmentId: Long, month: LocalDate, dueDate: LocalDate, amount: BigDecimal): Boolean =
        sql.sql(
            """
            insert into invoices (enrollment_id, reference_month, due_date, amount)
            values (:enrollment, :month, :due, :amount)
            on conflict (enrollment_id, reference_month) do nothing
            """,
        )
            .param("enrollment", enrollmentId)
            .param("month", month)
            .param("due", dueDate)
            .param("amount", amount)
            .update() > 0

    fun listOfMonth(sql: UserSql, schoolId: Long, month: LocalDate): List<Invoice> =
        sql.sql("$SELECT where i.school_id = :school and i.reference_month = :month")
            .param("school", schoolId)
            .param("month", month)
            .query { rs, _ -> map(rs) }
            .list()

    fun listOfStudent(sql: UserSql, schoolId: Long, studentId: Long): List<Invoice> =
        sql.sql("$SELECT where i.school_id = :school and e.student_id = :student order by i.reference_month desc, i.id")
            .param("school", schoolId)
            .param("student", studentId)
            .query { rs, _ -> map(rs) }
            .list()

    fun listOfTeacher(sql: UserSql, month: LocalDate?, studentId: Long?): List<Invoice> =
        sql.sql(
            """
            select id, reference_month, due_date, amount, status, paid_on, payment_method, student_name, student_phone,
                   guardian_name, guardian_phone, instrument_name
              from teacher_invoices(cast(:month as date), cast(:student as bigint))
            """,
        )
            .param("month", month, Types.DATE)
            .param("student", studentId, Types.BIGINT)
            .query { rs, _ ->
                Invoice(
                    id = rs.getLong("id"),
                    referenceMonth = rs.getObject("reference_month", LocalDate::class.java),
                    dueDate = rs.getObject("due_date", LocalDate::class.java),
                    amount = rs.getBigDecimal("amount"),
                    paid = rs.getString("status") == "paid",
                    paidOn = rs.getObject("paid_on", LocalDate::class.java),
                    paymentMethod = rs.getString("payment_method")?.let { value -> PaymentMethod.entries.first { it.value == value } },
                    cardFee = BigDecimal.ZERO,
                    payoutAmount = null,
                    studentName = rs.getString("student_name"),
                    studentPhone = rs.getString("student_phone"),
                    guardianName = rs.getString("guardian_name"),
                    guardianPhone = rs.getString("guardian_phone"),
                    instrumentName = rs.getString("instrument_name"),
                )
            }
            .list()

    fun find(sql: UserSql, schoolId: Long, id: Long): Invoice? =
        sql.sql("$SELECT where i.school_id = :school and i.id = :id")
            .param("school", schoolId)
            .param("id", id)
            .query { rs, _ -> map(rs) }
            .optional()
            .orElse(null)

    fun markPaid(sql: UserSql, schoolId: Long, id: Long, paidOn: LocalDate, method: PaymentMethod, cardFee: BigDecimal): Boolean =
        sql.sql(
            """
            update invoices
               set status = 'paid', paid_on = :paidOn, payment_method = cast(:method as payment_method), card_fee = :cardFee
             where id = :id and school_id = :school and status = 'open'
            """,
        )
            .param("paidOn", paidOn)
            .param("method", method.value)
            .param("cardFee", cardFee)
            .param("id", id)
            .param("school", schoolId)
            .update() > 0

    fun markOpen(sql: UserSql, schoolId: Long, id: Long): Boolean =
        sql.sql(
            """
            update invoices
               set status = 'open', paid_on = null, payment_method = null, card_fee = 0
             where id = :id and school_id = :school and status = 'paid'
            """,
        )
            .param("id", id)
            .param("school", schoolId)
            .update() > 0

    fun hasPayout(sql: UserSql, schoolId: Long, invoiceId: Long): Boolean =
        sql.sql("select exists (select 1 from payouts where invoice_id = :id and school_id = :school)")
            .param("id", invoiceId)
            .param("school", schoolId)
            .query(Boolean::class.java)
            .single()

    private fun enrollment(rs: ResultSet) = EnrollmentToBill(
        id = rs.getLong("id"),
        dueDay = rs.getInt("due_day"),
        startDate = rs.getObject("start_date", LocalDate::class.java),
        billingStart = rs.getObject("billing_start", LocalDate::class.java),
        monthlyFee = rs.getBigDecimal("monthly_fee"),
    )

    private fun map(rs: ResultSet) = Invoice(
        id = rs.getLong("id"),
        referenceMonth = rs.getObject("reference_month", LocalDate::class.java),
        dueDate = rs.getObject("due_date", LocalDate::class.java),
        amount = rs.getBigDecimal("amount"),
        paid = rs.getString("status") == "paid",
        paidOn = rs.getObject("paid_on", LocalDate::class.java),
        paymentMethod = rs.getString("payment_method")?.let { value -> PaymentMethod.entries.first { it.value == value } },
        cardFee = rs.getBigDecimal("card_fee"),
        payoutAmount = rs.getBigDecimal("payout_amount"),
        studentName = rs.getString("student_name"),
        studentPhone = rs.getString("student_phone"),
        guardianName = rs.getString("guardian_name"),
        guardianPhone = rs.getString("guardian_phone"),
        instrumentName = rs.getString("instrument_name"),
    )

    private companion object {
        const val ENROLLMENTS = """
            select id, due_day, start_date, greatest(start_date, created_at::date) as billing_start, monthly_fee
              from enrollments
             where status = 'active'
        """

        const val SELECT = """
            select i.id, i.reference_month, i.due_date, i.amount, i.status, i.paid_on, i.payment_method, i.card_fee, p.amount as payout_amount,
                   s.name as student_name, s.phone as student_phone,
                   g.name as guardian_name, g.phone as guardian_phone, ins.name as instrument_name
              from invoices i
              join enrollments e on e.id = i.enrollment_id
              join students s on s.id = e.student_id
              left join guardians g on g.id = s.guardian_id
              join instruments ins on ins.id = e.instrument_id
              left join payouts p on p.invoice_id = i.id
        """
    }
}
