package br.com.escolamusica.api.enrollments

import br.com.escolamusica.api.shared.database.UserSql
import org.springframework.stereotype.Repository

@Repository
class EnrollmentRepository {

    fun lock(sql: UserSql, schoolId: Long, id: Long): Boolean =
        sql.sql("select id from enrollments where id = :id and school_id = :school for update")
            .param("id", id)
            .param("school", schoolId)
            .query(Long::class.java)
            .optional()
            .isPresent

    fun studentExists(sql: UserSql, schoolId: Long, id: Long): Boolean =
        sql.sql("select exists (select 1 from students where id = :id and school_id = :school)")
            .param("id", id)
            .param("school", schoolId)
            .query(Boolean::class.java)
            .single()

    fun instrumentExists(sql: UserSql, schoolId: Long, id: Long): Boolean =
        sql.sql("select exists (select 1 from instruments where id = :id and school_id = :school)")
            .param("id", id)
            .param("school", schoolId)
            .query(Boolean::class.java)
            .single()

    fun classesPerWeek(sql: UserSql, schoolId: Long, planId: Long): Int? =
        sql.sql("select classes_per_week from plans where id = :id and school_id = :school")
            .param("id", planId)
            .param("school", schoolId)
            .query(Int::class.java)
            .optional()
            .orElse(null)

    fun insert(sql: UserSql, enrollment: SaveEnrollment): Long =
        sql.sql(
            """
            insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, start_date, due_day, status)
            values (:student, :instrument, :teacher, :plan, :fee, :start, :dueDay, cast(:status as enrollment_status))
            returning id
            """,
        )
            .bind(enrollment)
            .query(Long::class.java)
            .single()

    fun update(sql: UserSql, schoolId: Long, id: Long, enrollment: SaveEnrollment) {
        sql.sql(
            """
            update enrollments set student_id = :student, instrument_id = :instrument, teacher_id = :teacher,
                   plan_id = :plan, monthly_fee = :fee, start_date = :start, due_day = :dueDay,
                   status = cast(:status as enrollment_status)
             where id = :id and school_id = :school
            """,
        )
            .bind(enrollment)
            .param("id", id)
            .param("school", schoolId)
            .update()
    }

    fun deleteLinks(sql: UserSql, id: Long) {
        sql.sql("delete from enrollment_slots where enrollment_id = :id").param("id", id).update()
    }

    fun insertLinks(sql: UserSql, id: Long, slotIds: List<Long>) {
        slotIds.forEach {
            sql.sql("insert into enrollment_slots (enrollment_id, slot_id) values (:enrollment, :slot)")
                .param("enrollment", id)
                .param("slot", it)
                .update()
        }
    }

    private fun org.springframework.jdbc.core.simple.JdbcClient.StatementSpec.bind(enrollment: SaveEnrollment) =
        param("student", enrollment.studentId)
            .param("instrument", enrollment.instrumentId)
            .param("teacher", enrollment.teacherId)
            .param("plan", enrollment.planId)
            .param("fee", enrollment.monthlyFee)
            .param("start", enrollment.startDate)
            .param("dueDay", enrollment.dueDay)
            .param("status", enrollment.status.value)
}
