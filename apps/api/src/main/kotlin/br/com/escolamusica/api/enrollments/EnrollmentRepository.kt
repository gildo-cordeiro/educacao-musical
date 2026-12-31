package br.com.escolamusica.api.enrollments

import br.com.escolamusica.api.shared.database.UserSql
import org.springframework.stereotype.Repository
import java.math.BigDecimal
import java.sql.ResultSet
import java.time.LocalDate
import java.time.LocalTime

@Repository
class EnrollmentRepository {

    fun lock(sql: UserSql, schoolId: Long, id: Long): Boolean =
        sql.sql("select id from enrollments where id = :id and school_id = :school for update")
            .param("id", id)
            .param("school", schoolId)
            .query(Long::class.java)
            .optional()
            .isPresent

    fun callerTeacherId(sql: UserSql): Long? =
        sql.sql("select my_teacher_id()").query { rs, _ -> rs.getObject(1) as Long? }.list().firstOrNull()

    fun planPrice(sql: UserSql, schoolId: Long, planId: Long, instrumentId: Long): BigDecimal? =
        sql.sql(
            """
            select case i.price_tier when 'drums' then p.drums_price else p.standard_price end
              from plans p, instruments i
             where p.id = :plan and i.id = :instrument and p.school_id = :school and i.school_id = :school
            """,
        )
            .param("plan", planId)
            .param("instrument", instrumentId)
            .param("school", schoolId)
            .query(BigDecimal::class.java)
            .optional()
            .orElse(null)

    fun feeOf(sql: UserSql, schoolId: Long, id: Long): BigDecimal? =
        sql.sql("select monthly_fee from enrollments where id = :id and school_id = :school")
            .param("id", id)
            .param("school", schoolId)
            .query(BigDecimal::class.java)
            .optional()
            .orElse(null)

    fun statusOf(sql: UserSql, schoolId: Long, id: Long): String? =
        sql.sql("select status::text from enrollments where id = :id and school_id = :school")
            .param("id", id)
            .param("school", schoolId)
            .query(String::class.java)
            .optional()
            .orElse(null)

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

    fun delete(sql: UserSql, schoolId: Long, id: Long) {
        sql.sql("delete from enrollments where id = :id and school_id = :school").param("id", id).param("school", schoolId).update()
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

    fun listForOwner(sql: UserSql, schoolId: Long, studentId: Long?): List<EnrollmentRow> =
        sql.sql(
            """
            $OWNER_SELECT
             where e.school_id = :school and (cast(:student as bigint) is null or e.student_id = :student)
             order by s.name, e.id
            """,
        )
            .param("school", schoolId)
            .param("student", studentId)
            .query { rs, _ -> rs.toRow(true) }
            .list()

    fun listForTeacher(sql: UserSql, schoolId: Long, studentId: Long?): List<EnrollmentRow> =
        sql.sql(
            """
            $TEACHER_SELECT
             where s.school_id = :school and e.status = 'active' and (cast(:student as bigint) is null or e.student_id = :student)
             order by s.name, e.id
            """,
        )
            .param("school", schoolId)
            .param("student", studentId)
            .query { rs, _ -> rs.toRow(true) }
            .list()

    fun listOfTeacher(sql: UserSql, schoolId: Long, teacherId: Long, studentId: Long?, withFee: Boolean): List<EnrollmentRow> =
        sql.sql(
            """
            $OWNER_SELECT
             where e.school_id = :school and e.teacher_id = :teacher and (cast(:student as bigint) is null or e.student_id = :student)
             order by s.name, e.id
            """,
        )
            .param("school", schoolId)
            .param("teacher", teacherId)
            .param("student", studentId)
            .query { rs, _ -> rs.toRow(withFee) }
            .list()

    fun slotsOf(sql: UserSql, enrollmentIds: List<Long>): Map<Long, List<EnrollmentSlot>> {
        if (enrollmentIds.isEmpty()) return emptyMap()
        val rows = sql.sql(
            """
            select es.enrollment_id, sl.id, sl.weekday, sl.start_time, sl.duration_min, r.name as room_name
              from enrollment_slots es
              join slots sl on sl.id = es.slot_id
              join rooms r on r.id = sl.room_id
             where es.enrollment_id in (:ids)
             order by sl.weekday, sl.start_time
            """,
        )
            .param("ids", enrollmentIds)
            .query { rs, _ ->
                rs.getLong("enrollment_id") to EnrollmentSlot(
                    id = rs.getLong("id"),
                    weekday = rs.getInt("weekday"),
                    startTime = rs.getObject("start_time", LocalTime::class.java),
                    durationMin = rs.getInt("duration_min"),
                    roomName = rs.getString("room_name"),
                )
            }
            .list()
        return rows.groupBy({ it.first }, { it.second })
    }

    private fun ResultSet.toRow(withFee: Boolean = true) = EnrollmentRow(
        id = getLong("id"),
        studentId = getLong("student_id"),
        studentName = getString("student_name"),
        instrumentId = getLong("instrument_id"),
        instrumentName = getString("instrument_name"),
        teacherId = getLong("teacher_id"),
        teacherName = getString("teacher_name"),
        planId = getLong("plan_id"),
        planName = getString("plan_name"),
        classesPerWeek = getInt("classes_per_week"),
        monthlyFee = if (withFee) getBigDecimal("monthly_fee") else null,
        startDate = getObject("start_date", LocalDate::class.java),
        dueDay = getInt("due_day"),
        status = EnrollmentStatus.entries.first { it.value == getString("status") },
    )

    private companion object {
        const val OWNER_SELECT = """
            select e.id, e.student_id, s.name as student_name, e.instrument_id, i.name as instrument_name,
                   e.teacher_id, t.name as teacher_name, e.plan_id, p.name as plan_name, p.classes_per_week,
                   e.monthly_fee, e.start_date, e.due_day, e.status::text as status
              from enrollments e
              join students s on s.id = e.student_id
              join instruments i on i.id = e.instrument_id
              join teachers t on t.id = e.teacher_id
              join plans p on p.id = e.plan_id
        """
        const val TEACHER_SELECT = """
            select e.id, e.student_id, s.name as student_name, e.instrument_id, i.name as instrument_name,
                   e.teacher_id, t.name as teacher_name, e.plan_id, p.name as plan_name, p.classes_per_week,
                   null::numeric as monthly_fee, e.start_date, e.due_day, e.status::text as status
              from teacher_enrollments e
              join students s on s.id = e.student_id
              join instruments i on i.id = e.instrument_id
              join teachers t on t.id = e.teacher_id
              join plans p on p.id = e.plan_id
        """
    }
}
