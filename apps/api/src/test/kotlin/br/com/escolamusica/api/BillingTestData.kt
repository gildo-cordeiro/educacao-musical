package br.com.escolamusica.api

import org.springframework.jdbc.core.simple.JdbcClient

object BillingTestData {

    fun enrollment(jdbc: JdbcClient, student: String, fee: Int = 200, dueDay: Int = 10): Long {
        val school = jdbc.sql("select id from schools where name = 'Educação Musical'").query(Long::class.java).single()
        val teacher = jdbc.sql("select id from teachers where name = 'Prof Cobrança' and school_id = :school")
            .param("school", school).query(Long::class.java).optional().orElseGet {
                jdbc.sql("insert into teachers (name, payout_percentage, school_id) values ('Prof Cobrança', 50, :school) returning id")
                    .param("school", school).query(Long::class.java).single()
            }
        val studentId = jdbc.sql("insert into students (name, school_id) values (:name, :school) returning id")
            .param("name", student).param("school", school).query(Long::class.java).single()
        return jdbc.sql(
            """
            insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, start_date, due_day, school_id)
            values (:student, (select id from instruments where school_id = :school limit 1), :teacher,
                    (select id from plans where school_id = :school limit 1), :fee, current_date, :dueDay, :school)
            returning id
            """,
        )
            .param("student", studentId).param("teacher", teacher).param("fee", fee).param("dueDay", dueDay).param("school", school)
            .query(Long::class.java).single()
    }

    fun invoiceOf(jdbc: JdbcClient, enrollment: Long): Long =
        jdbc.sql("select id from invoices where enrollment_id = :e order by reference_month limit 1")
            .param("e", enrollment).query(Long::class.java).single()
}
