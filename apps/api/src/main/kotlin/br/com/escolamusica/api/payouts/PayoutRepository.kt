package br.com.escolamusica.api.payouts

import br.com.escolamusica.api.shared.database.UserSql
import org.springframework.stereotype.Repository
import java.time.LocalDate

@Repository
class PayoutRepository {

    fun listOfMonth(sql: UserSql, schoolId: Long, month: LocalDate): List<Payout> =
        sql.sql(
            """
            select p.id, p.amount, p.status, p.paid_on, t.id as teacher_id, t.name as teacher_name, t.pix_key,
                   i.reference_month, s.name as student_name, ins.name as instrument_name
              from payouts p
              join teachers t on t.id = p.teacher_id
              join invoices i on i.id = p.invoice_id
              join enrollments e on e.id = i.enrollment_id
              join students s on s.id = e.student_id
              join instruments ins on ins.id = e.instrument_id
             where p.school_id = :school and i.reference_month = :month
            """,
        )
            .param("school", schoolId)
            .param("month", month)
            .query { rs, _ ->
                Payout(
                    id = rs.getLong("id"),
                    amount = rs.getBigDecimal("amount"),
                    paid = rs.getString("status") == "paid",
                    paidOn = rs.getObject("paid_on", LocalDate::class.java),
                    teacherId = rs.getLong("teacher_id"),
                    teacherName = rs.getString("teacher_name"),
                    teacherPixKey = rs.getString("pix_key"),
                    referenceMonth = rs.getObject("reference_month", LocalDate::class.java),
                    studentName = rs.getString("student_name"),
                    instrumentName = rs.getString("instrument_name"),
                )
            }
            .list()

    fun exists(sql: UserSql, schoolId: Long, id: Long): Boolean =
        sql.sql("select exists (select 1 from payouts where id = :id and school_id = :school)")
            .param("id", id)
            .param("school", schoolId)
            .query(Boolean::class.java)
            .single()

    fun markPaid(sql: UserSql, schoolId: Long, ids: List<Long>, paidOn: LocalDate): Int =
        sql.sql(
            """
            update payouts set status = 'paid', paid_on = :paidOn
             where id = any(cast(:ids as bigint[])) and status = 'pending' and school_id = :school
            """,
        )
            .param("paidOn", paidOn)
            .param("ids", ids.joinToString(",", "{", "}"))
            .param("school", schoolId)
            .update()

    fun markPending(sql: UserSql, schoolId: Long, id: Long) {
        sql.sql("update payouts set status = 'pending', paid_on = null where id = :id and status = 'paid' and school_id = :school")
            .param("id", id)
            .param("school", schoolId)
            .update()
    }

    fun deleteIfInvoiceUnpaid(sql: UserSql, schoolId: Long, id: Long) {
        sql.sql(
            """
            delete from payouts p using invoices i
             where p.id = :id and p.school_id = :school and i.id = p.invoice_id and p.status = 'pending' and i.status <> 'paid'
            """,
        )
            .param("id", id)
            .param("school", schoolId)
            .update()
    }

    fun mineGrouped(sql: UserSql, month: LocalDate): List<PayoutGroup> =
        sql.sql("select status, paid_on, payouts, total from my_payout_groups(:month)")
            .param("month", month)
            .query { rs, _ ->
                PayoutGroup(
                    paid = rs.getString("status") == "paid",
                    paidOn = rs.getObject("paid_on", LocalDate::class.java),
                    payouts = rs.getLong("payouts"),
                    total = rs.getBigDecimal("total"),
                )
            }
            .list()

    fun mineDetailed(sql: UserSql, month: LocalDate): List<PayoutDetail> =
        sql.sql("select id, amount, status, paid_on, student_name, instrument_name from my_payout_details(:month)")
            .param("month", month)
            .query { rs, _ ->
                PayoutDetail(
                    id = rs.getLong("id"),
                    amount = rs.getBigDecimal("amount"),
                    paid = rs.getString("status") == "paid",
                    paidOn = rs.getObject("paid_on", LocalDate::class.java),
                    studentName = rs.getString("student_name"),
                    instrumentName = rs.getString("instrument_name"),
                )
            }
            .list()

    fun schoolGrouped(sql: UserSql, month: LocalDate): List<Payout> =
        sql.sql("select teacher_id, teacher_name, status, paid_on, payouts, total from school_payout_groups(:month)")
            .param("month", month)
            .query { rs, _ ->
                Payout(
                    id = 0,
                    amount = rs.getBigDecimal("total"),
                    paid = rs.getString("status") == "paid",
                    paidOn = rs.getObject("paid_on", LocalDate::class.java),
                    teacherId = rs.getLong("teacher_id"),
                    teacherName = rs.getString("teacher_name"),
                    teacherPixKey = null,
                    referenceMonth = month,
                    studentName = rs.getLong("payouts").let { if (it == 1L) "1 repasse" else "$it repasses" },
                    instrumentName = "",
                )
            }
            .list()
            .mapIndexed { index, payout -> payout.copy(id = -(index + 1L)) }

    fun schoolDetailed(sql: UserSql, month: LocalDate): List<Payout> =
        sql.sql("select id, amount, status, paid_on, teacher_id, teacher_name, student_name, instrument_name from school_payout_details(:month)")
            .param("month", month)
            .query { rs, _ ->
                Payout(
                    id = rs.getLong("id"),
                    amount = rs.getBigDecimal("amount"),
                    paid = rs.getString("status") == "paid",
                    paidOn = rs.getObject("paid_on", LocalDate::class.java),
                    teacherId = rs.getLong("teacher_id"),
                    teacherName = rs.getString("teacher_name"),
                    teacherPixKey = null,
                    referenceMonth = month,
                    studentName = rs.getString("student_name"),
                    instrumentName = rs.getString("instrument_name"),
                )
            }
            .list()
}
