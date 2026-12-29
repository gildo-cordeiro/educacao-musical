package br.com.escolamusica.api.lessons

import br.com.escolamusica.api.shared.database.SqlSession
import org.springframework.stereotype.Repository
import java.time.LocalDate

@Repository
class LessonRepository {

    fun deleteUntouchedOfSlot(sql: SqlSession, schoolId: Long, slotId: Long, from: LocalDate?) {
        sql.sql(
            """
            delete from lessons l
             where l.slot_id = :slot and l.school_id = :school and (cast(:from as date) is null or l.date >= cast(:from as date))
               and $UNTOUCHED
            """,
        )
            .param("slot", slotId)
            .param("school", schoolId)
            .param("from", from)
            .update()
    }

    fun insertMissing(sql: SqlSession, schoolId: Long, date: LocalDate): Int =
        sql.sql(
            """
            insert into lessons (slot_id, date, teacher_id, room_id, start_time, duration_min)
            select s.id, :date, s.teacher_id, s.room_id, s.start_time, s.duration_min
              from slots s
             where s.active and s.weekday = :weekday and s.school_id = :school
               and exists (${studentsOfSlot("s.id")})
            on conflict (slot_id, date) do nothing
            """,
        )
            .param("date", date)
            .param("weekday", date.dayOfWeek.value % DAYS_IN_WEEK)
            .param("school", schoolId)
            .update()

    fun deleteUnmarkedAttendanceOfLeavers(sql: SqlSession, schoolId: Long, date: LocalDate) {
        sql.sql(
            """
            delete from attendance a using lessons l
             where a.lesson_id = l.id and l.date = :date and l.slot_id is not null and l.status = 'scheduled'
               and l.school_id = :school and a.status is null
               and a.student_id not in (${studentsOfSlot("l.slot_id")})
            """,
        )
            .param("date", date)
            .param("school", schoolId)
            .update()
    }

    fun deleteUntouchedWithoutStudents(sql: SqlSession, schoolId: Long, date: LocalDate) {
        sql.sql(
            """
            delete from lessons l
             where l.date = :date and l.slot_id is not null and l.school_id = :school
               and $UNTOUCHED and not exists (${studentsOfSlot("l.slot_id")})
            """,
        )
            .param("date", date)
            .param("school", schoolId)
            .update()
    }

    fun insertMissingAttendance(sql: SqlSession, schoolId: Long, date: LocalDate) {
        sql.sql(
            """
            insert into attendance (lesson_id, student_id)
            select l.id, st.student_id
              from lessons l join slots s on s.id = l.slot_id
                   cross join lateral (${studentsOfSlot("l.slot_id")}) st
             where l.date = :date and s.active and l.status = 'scheduled' and l.school_id = :school
            on conflict (lesson_id, student_id) do nothing
            """,
        )
            .param("date", date)
            .param("school", schoolId)
            .update()
    }

    private companion object {
        const val DAYS_IN_WEEK = 7

        const val UNTOUCHED = """l.status = 'scheduled' and l.report is null
               and not exists (select 1 from attendance a where a.lesson_id = l.id and a.status is not null)
               and not exists (select 1 from lessons m where m.makeup_for_id = l.id)"""

        fun studentsOfSlot(slot: String) = """
            select distinct e.student_id
              from enrollment_slots es join enrollments e on e.id = es.enrollment_id
             where es.slot_id = $slot and e.status = 'active'
               and :date >= greatest(e.start_date, cast(e.created_at as date))"""
    }
}
