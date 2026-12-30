package br.com.escolamusica.api.home

import br.com.escolamusica.api.shared.database.UserSql
import org.springframework.stereotype.Repository
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit

@Repository
class HomeRepository {

    fun money(sql: UserSql, schoolId: Long, today: LocalDate) = MoneySummary(
        overdue = total(sql, "select count(*), coalesce(sum(amount), 0) from invoices where school_id = :school and status = 'open' and due_date < :today", schoolId, today),
        dueToday = total(sql, "select count(*), coalesce(sum(amount), 0) from invoices where school_id = :school and status = 'open' and due_date = :today", schoolId, today),
        payoutsToPay = total(sql, "select count(*), coalesce(sum(amount), 0) from payouts where school_id = :school and status = 'pending'", schoolId, today),
    )

    fun openInvoices(sql: UserSql, schoolId: Long, today: LocalDate): List<AttentionItem> =
        sql.sql(
            """
            select s.name as student_name, i.reference_month, i.due_date, i.amount
              from invoices i
              join enrollments e on e.id = i.enrollment_id
              join students s on s.id = e.student_id
             where i.school_id = :school and i.status = 'open' and i.due_date <= :today
             order by i.due_date, s.name
             limit :limit
            """,
        )
            .param("school", schoolId)
            .param("today", today)
            .param("limit", LIMIT)
            .query { rs, _ ->
                val due = rs.getObject("due_date", LocalDate::class.java)
                val late = ChronoUnit.DAYS.between(due, today).toInt()
                val month = rs.getObject("reference_month", LocalDate::class.java)
                AttentionItem(
                    kind = if (late > 0) "overdue_invoice" else "due_invoice",
                    title = rs.getString("student_name"),
                    detail = "Mensalidade de ${month.format(MONTH)}",
                    dueDate = due,
                    daysLate = late,
                    amount = rs.getBigDecimal("amount"),
                )
            }
            .list()

    fun pendingPayouts(sql: UserSql, schoolId: Long): List<AttentionItem> =
        sql.sql(
            """
            select t.name as teacher_name, sum(p.amount) as amount
              from payouts p
              join teachers t on t.id = p.teacher_id
             where p.school_id = :school and p.status = 'pending'
             group by t.id, t.name
             order by t.name
             limit :limit
            """,
        )
            .param("school", schoolId)
            .param("limit", LIMIT)
            .query { rs, _ ->
                AttentionItem("payout", rs.getString("teacher_name"), "Repasse a pagar", null, 0, rs.getBigDecimal("amount"))
            }
            .list()

    private fun total(sql: UserSql, query: String, schoolId: Long, today: LocalDate): MoneyTotal =
        sql.sql(query).param("school", schoolId).param("today", today)
            .query { rs, _ -> MoneyTotal(rs.getInt(1), rs.getBigDecimal(2)) }
            .single()

    private companion object {
        const val LIMIT = 8
        val MONTH: DateTimeFormatter = DateTimeFormatter.ofPattern("MM/yyyy")
    }
}
