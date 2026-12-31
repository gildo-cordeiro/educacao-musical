package br.com.escolamusica.api.leads

import br.com.escolamusica.api.shared.database.UserSql
import org.springframework.stereotype.Repository
import java.time.OffsetDateTime

@Repository
class LeadRepository {

    fun list(sql: UserSql, schoolId: Long): List<LeadRecord> =
        sql.sql(
            """
            select l.id, l.name, l.phone, l.instrument_id, i.name as instrument_name, l.teacher_id, t.name as teacher_name,
                   l.trial_class_at, l.status::text as status, l.student_id
              from leads l
              left join instruments i on i.id = l.instrument_id
              left join teachers t on t.id = l.teacher_id
             where l.school_id = :school
             order by l.trial_class_at desc nulls last, l.id desc
            """,
        )
            .param("school", schoolId)
            .query { rs, _ ->
                LeadRecord(
                    id = rs.getLong("id"),
                    name = rs.getString("name"),
                    phone = rs.getString("phone"),
                    instrumentId = rs.getLong("instrument_id").takeUnless { rs.wasNull() },
                    instrumentName = rs.getString("instrument_name"),
                    teacherId = rs.getLong("teacher_id").takeUnless { rs.wasNull() },
                    teacherName = rs.getString("teacher_name"),
                    trialClassAt = rs.getObject("trial_class_at", OffsetDateTime::class.java),
                    status = rs.getString("status"),
                    studentId = rs.getLong("student_id").takeUnless { rs.wasNull() },
                )
            }
            .list()

    fun callerTeacherId(sql: UserSql): Long? =
        sql.sql("select my_teacher_id()").query { rs, _ -> rs.getObject(1) as Long? }.list().firstOrNull()

    fun statusOf(sql: UserSql, schoolId: Long, id: Long): String? =
        sql.sql("select status::text from leads where id = :id and school_id = :school for update")
            .param("id", id)
            .param("school", schoolId)
            .query(String::class.java)
            .optional()
            .orElse(null)

    fun insert(sql: UserSql, lead: SaveLead): Long =
        sql.sql(
            """
            insert into leads (name, phone, instrument_id, teacher_id, trial_class_at, status)
            values (:name, :phone, :instrument, :teacher, :trial, cast(coalesce(:status, 'scheduled') as lead_status))
            returning id
            """,
        )
            .param("name", lead.name)
            .param("phone", lead.phone)
            .param("instrument", lead.instrumentId)
            .param("teacher", lead.teacherId)
            .param("trial", lead.trialClassAt)
            .param("status", lead.status)
            .query(Long::class.java)
            .single()

    fun update(sql: UserSql, schoolId: Long, id: Long, lead: SaveLead, status: String) {
        sql.sql(
            """
            update leads set name = :name, phone = :phone, instrument_id = :instrument, teacher_id = :teacher,
                             trial_class_at = :trial, status = cast(:status as lead_status)
             where id = :id and school_id = :school
            """,
        )
            .param("name", lead.name)
            .param("phone", lead.phone)
            .param("instrument", lead.instrumentId)
            .param("teacher", lead.teacherId)
            .param("trial", lead.trialClassAt)
            .param("status", status)
            .param("id", id)
            .param("school", schoolId)
            .update()
    }

    fun delete(sql: UserSql, schoolId: Long, id: Long) {
        sql.sql("delete from leads where id = :id and school_id = :school").param("id", id).param("school", schoolId).update()
    }

    fun setStatus(sql: UserSql, schoolId: Long, id: Long, status: String) {
        sql.sql("update leads set status = cast(:status as lead_status) where id = :id and school_id = :school")
            .param("status", status)
            .param("id", id)
            .param("school", schoolId)
            .update()
    }

    fun markEnrolled(sql: UserSql, schoolId: Long, id: Long, studentId: Long) {
        sql.sql("update leads set status = 'enrolled', student_id = :student where id = :id and school_id = :school")
            .param("student", studentId)
            .param("id", id)
            .param("school", schoolId)
            .update()
    }

    fun instrumentExists(sql: UserSql, schoolId: Long, id: Long): Boolean =
        sql.sql("select exists (select 1 from instruments where id = :id and school_id = :school)")
            .param("id", id)
            .param("school", schoolId)
            .query(Boolean::class.java)
            .single()

    fun teacherExists(sql: UserSql, schoolId: Long, id: Long): Boolean =
        sql.sql("select exists (select 1 from teachers where id = :id and school_id = :school)")
            .param("id", id)
            .param("school", schoolId)
            .query(Boolean::class.java)
            .single()

    fun studentExists(sql: UserSql, schoolId: Long, id: Long): Boolean =
        sql.sql("select exists (select 1 from students where id = :id and school_id = :school)")
            .param("id", id)
            .param("school", schoolId)
            .query(Boolean::class.java)
            .single()
}
