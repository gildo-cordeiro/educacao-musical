package br.com.escolamusica.api.lessons

import br.com.escolamusica.api.shared.database.SqlSession
import br.com.escolamusica.api.shared.database.UserSql
import org.springframework.stereotype.Repository
import java.time.LocalDate
import java.time.LocalTime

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

    fun listInPeriod(sql: UserSql, schoolId: Long, from: LocalDate, to: LocalDate): List<LessonRecord> =
        sql.sql(
            """
            select l.id, l.date, l.start_time, l.duration_min, l.status::text as status, l.report,
                   l.room_id, r.name as room_name, l.teacher_id, t.name as teacher_name, o.date as makeup_for_date
              from lessons l
              join rooms r on r.id = l.room_id
              join teachers t on t.id = l.teacher_id
              left join lessons o on o.id = l.makeup_for_id
             where l.school_id = :school and l.date between :from and :to
             order by l.date, l.start_time, l.id
            """,
        )
            .param("school", schoolId)
            .param("from", from)
            .param("to", to)
            .query { rs, _ ->
                LessonRecord(
                    id = rs.getLong("id"),
                    date = rs.getObject("date", LocalDate::class.java),
                    startTime = rs.getObject("start_time", LocalTime::class.java),
                    durationMin = rs.getInt("duration_min"),
                    status = rs.getString("status"),
                    report = rs.getString("report"),
                    roomId = rs.getLong("room_id"),
                    roomName = rs.getString("room_name"),
                    teacherId = rs.getLong("teacher_id"),
                    teacherName = rs.getString("teacher_name"),
                    makeupForDate = rs.getObject("makeup_for_date", LocalDate::class.java),
                )
            }
            .list()

    fun attendanceOf(sql: UserSql, schoolId: Long, lessonIds: List<Long>): List<AttendanceRecord> {
        if (lessonIds.isEmpty()) return emptyList()
        return sql.sql(
            """
            select a.lesson_id, a.student_id, s.name as student_name, a.status::text as status, a.note,
                   mk.id as makeup_id, mk.date as makeup_date, mk.start_time as makeup_start, mk.room_id as makeup_room
              from attendance a
              join students s on s.id = a.student_id
              left join lateral (
                select m.id, m.date, m.start_time, m.room_id
                  from lessons m join attendance am on am.lesson_id = m.id and am.student_id = a.student_id
                 where m.makeup_for_id = a.lesson_id and m.status <> 'cancelled'
                 limit 1
              ) mk on true
             where a.lesson_id in (:ids) and a.school_id = :school
             order by s.name, a.student_id
            """,
        )
            .param("ids", lessonIds)
            .param("school", schoolId)
            .query { rs, _ ->
                AttendanceRecord(
                    lessonId = rs.getLong("lesson_id"),
                    studentId = rs.getLong("student_id"),
                    studentName = rs.getString("student_name"),
                    status = rs.getString("status"),
                    note = rs.getString("note"),
                    makeup = rs.getLong("makeup_id").takeUnless { rs.wasNull() }?.let {
                        MakeupRecord(
                            lessonId = it,
                            date = rs.getObject("makeup_date", LocalDate::class.java),
                            startTime = rs.getObject("makeup_start", LocalTime::class.java),
                            roomId = rs.getLong("makeup_room"),
                        )
                    },
                )
            }
            .list()
    }

    fun holidaysInPeriod(sql: UserSql, schoolId: Long, from: LocalDate, to: LocalDate): List<HolidayRecord> =
        sql.sql("select date, name from holidays where school_id = :school and date between :from and :to order by date")
            .param("school", schoolId)
            .param("from", from)
            .param("to", to)
            .query { rs, _ -> HolidayRecord(rs.getObject("date", LocalDate::class.java), rs.getString("name")) }
            .list()

    fun exists(sql: UserSql, schoolId: Long, id: Long): Boolean =
        sql.sql("select exists (select 1 from lessons where id = :id and school_id = :school)")
            .param("id", id)
            .param("school", schoolId)
            .query(Boolean::class.java)
            .single()

    fun saveRecord(sql: UserSql, lessonId: Long, report: String?, attendanceJson: String) {
        sql.sql("select save_lesson_record(:lesson, :report, cast(:attendance as jsonb))")
            .param("lesson", lessonId)
            .param("report", report)
            .param("attendance", attendanceJson)
            .query()
            .singleRow()
    }

    fun cancel(sql: UserSql, lessonId: Long) {
        sql.sql("update lessons set status = 'cancelled' where id = :id")
            .param("id", lessonId)
            .update()
    }

    fun restore(sql: UserSql, lessonId: Long) {
        sql.sql(
            """
            update lessons l
               set status = cast(case
                 when exists (select 1 from attendance a where a.lesson_id = l.id)
                  and not exists (select 1 from attendance a where a.lesson_id = l.id and a.status is null) then 'held'
                 else 'scheduled'
               end as lesson_status)
             where l.id = :id
            """,
        )
            .param("id", lessonId)
            .update()
    }

    fun scheduleMakeup(sql: UserSql, lessonId: Long, makeup: MakeupCommand): Long =
        sql.sql("select schedule_makeup(:lesson, :student, :date, :start, :room)")
            .param("lesson", lessonId)
            .param("student", makeup.studentId)
            .param("date", makeup.date)
            .param("start", makeup.startTime)
            .param("room", makeup.roomId)
            .query(Long::class.java)
            .single()

    fun unscheduleMakeup(sql: UserSql, lessonId: Long, studentId: Long) {
        sql.sql("select unschedule_makeup(:lesson, :student)")
            .param("lesson", lessonId)
            .param("student", studentId)
            .query()
            .singleRow()
    }

    fun upsertHoliday(sql: UserSql, schoolId: Long, date: LocalDate, name: String?) {
        sql.sql(
            """
            insert into holidays (school_id, date, name) values (:school, :date, :name)
            on conflict (school_id, date) do update set name = excluded.name
            """,
        )
            .param("school", schoolId)
            .param("date", date)
            .param("name", name)
            .update()
    }

    fun deleteHoliday(sql: UserSql, schoolId: Long, date: LocalDate): Int =
        sql.sql("delete from holidays where school_id = :school and date = :date")
            .param("school", schoolId)
            .param("date", date)
            .update()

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
