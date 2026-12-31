package br.com.escolamusica.api.enrollments

import br.com.escolamusica.api.shared.database.UserSql
import org.springframework.stereotype.Repository
import java.time.LocalDate

@Repository
class FeeReadjustmentRepository {

    fun differences(sql: UserSql, schoolId: Long): List<FeeDifference> =
        sql.sql(
            """
            select e.id, s.name as student_name, i.name as instrument_name, p.name as plan_name, p.classes_per_week,
                   e.monthly_fee, $PLAN_FEE as plan_fee
              from enrollments e
              join students s on s.id = e.student_id
              join instruments i on i.id = e.instrument_id
              join plans p on p.id = e.plan_id
             where e.school_id = :school and e.status = 'active' and e.monthly_fee <> $PLAN_FEE
             order by p.name, e.monthly_fee, s.name, e.id
            """,
        )
            .param("school", schoolId)
            .query { rs, _ ->
                FeeDifference(
                    enrollmentId = rs.getLong("id"),
                    studentName = rs.getString("student_name"),
                    instrumentName = rs.getString("instrument_name"),
                    planName = rs.getString("plan_name"),
                    classesPerWeek = rs.getInt("classes_per_week"),
                    currentFee = rs.getBigDecimal("monthly_fee"),
                    planFee = rs.getBigDecimal("plan_fee"),
                )
            }
            .list()

    fun summary(sql: UserSql, schoolId: Long, enrollmentIds: List<Long>, from: LocalDate): FeeReadjustmentSummary =
        sql.sql(
            """
            select count(*) as enrollments,
                   coalesce(sum(e.monthly_fee), 0) as before,
                   coalesce(sum($PLAN_FEE), 0) as after,
                   coalesce(sum((select count(*) from invoices v
                                  where v.enrollment_id = e.id and v.status = 'open' and v.reference_month >= :from)), 0) as open_invoices,
                   coalesce(sum((select count(*) from invoices v
                                  where v.enrollment_id = e.id and v.status = 'paid' and v.reference_month >= :from)), 0) as paid_invoices
              from enrollments e
              join instruments i on i.id = e.instrument_id
              join plans p on p.id = e.plan_id
             where e.school_id = :school and e.id in (:ids)
            """,
        )
            .param("school", schoolId)
            .param("ids", enrollmentIds)
            .param("from", from)
            .query { rs, _ ->
                FeeReadjustmentSummary(
                    enrollments = rs.getInt("enrollments"),
                    openInvoices = rs.getInt("open_invoices"),
                    paidInvoicesKept = rs.getInt("paid_invoices"),
                    monthlyBefore = rs.getBigDecimal("before"),
                    monthlyAfter = rs.getBigDecimal("after"),
                )
            }
            .single()

    fun openInvoicesBefore(sql: UserSql, enrollmentIds: List<Long>, from: LocalDate): List<OpenInvoiceSnapshot> =
        sql.sql("select enrollment_id, reference_month, amount, due_date from invoices where enrollment_id in (:ids) and status = 'open' and reference_month < :from")
            .param("ids", enrollmentIds)
            .param("from", from)
            .query { rs, _ ->
                OpenInvoiceSnapshot(
                    rs.getLong("enrollment_id"),
                    rs.getObject("reference_month", LocalDate::class.java),
                    rs.getBigDecimal("amount"),
                    rs.getObject("due_date", LocalDate::class.java),
                )
            }
            .list()

    fun applyPlanFees(sql: UserSql, schoolId: Long, enrollmentIds: List<Long>) {
        sql.sql(
            """
            update enrollments e
               set monthly_fee = $PLAN_FEE
              from instruments i, plans p
             where i.id = e.instrument_id and p.id = e.plan_id
               and e.school_id = :school and e.status = 'active' and e.id in (:ids)
            """,
        )
            .param("school", schoolId)
            .param("ids", enrollmentIds)
            .update()
    }

    fun syncOpenInvoices(sql: UserSql, enrollmentIds: List<Long>, from: LocalDate) {
        sql.sql(
            """
            update invoices v
               set amount = e.monthly_fee
              from enrollments e
             where e.id = v.enrollment_id and e.id in (:ids) and v.status = 'open' and v.reference_month >= :from
            """,
        )
            .param("ids", enrollmentIds)
            .param("from", from)
            .update()
    }

    fun restoreInvoice(sql: UserSql, snapshot: OpenInvoiceSnapshot) {
        sql.sql(
            """
            insert into invoices (enrollment_id, reference_month, due_date, amount)
            values (:enrollment, :month, :due, :amount)
            on conflict (enrollment_id, reference_month) do update
               set amount = excluded.amount, due_date = excluded.due_date
             where invoices.status = 'open'
            """,
        )
            .param("enrollment", snapshot.enrollmentId)
            .param("month", snapshot.referenceMonth)
            .param("due", snapshot.dueDate)
            .param("amount", snapshot.amount)
            .update()
    }

    private companion object {
        const val PLAN_FEE = "case i.price_tier when 'drums' then p.drums_price else p.standard_price end"
    }
}
