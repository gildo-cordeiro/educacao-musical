package br.com.escolamusica.api.lessons

import br.com.escolamusica.api.shared.database.SqlSession
import br.com.escolamusica.api.shared.database.UserSql
import br.com.escolamusica.api.shared.web.NotFoundException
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
                   l.room_id, r.name as room_name, l.teacher_id, coalesce(teacher_name_of(l.teacher_id), 'Professor') as teacher_name, o.date as makeup_for_date,
                   f.date as moved_from_date, mv.date as moved_to_date
              from lessons l
              join rooms r on r.id = l.room_id
              left join lessons o on o.id = l.makeup_for_id
              left join lessons f on f.id = l.moved_from_id
              left join lateral (select n.date from lessons n where n.moved_from_id = l.id limit 1) mv on true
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
                    movedFromDate = rs.getObject("moved_from_date", LocalDate::class.java),
                    movedToDate = rs.getObject("moved_to_date", LocalDate::class.java),
                )
            }
            .list()

    fun attendanceOf(sql: UserSql, schoolId: Long, lessonIds: List<Long>): List<AttendanceRecord> {
        if (lessonIds.isEmpty()) return emptyList()
        return sql.sql(
            """
            select a.lesson_id, a.student_id, coalesce(s.name, 'Aluno') as student_name, a.status::text as status, a.note,
                   mk.id as makeup_id, mk.date as makeup_date, mk.start_time as makeup_start, mk.room_id as makeup_room
              from attendance a
              left join students s on s.id = a.student_id
              left join lateral (
                select m.id, m.date, m.start_time, m.room_id
                  from lessons m join attendance am on am.lesson_id = m.id and am.student_id = a.student_id
                 where m.makeup_for_id = a.lesson_id and m.status <> 'cancelled'
                 limit 1
              ) mk on true
             where a.lesson_id in (:ids) and a.school_id = :school
             order by coalesce(s.name, 'Aluno'), a.student_id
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

    fun callerTeacherId(sql: UserSql): Long? =
        sql.sql("select my_teacher_id()").query { rs, _ -> rs.getObject(1) as Long? }.list().firstOrNull()

    fun teacherOf(sql: UserSql, schoolId: Long, id: Long): Long? =
        sql.sql("select teacher_id from lessons where id = :id and school_id = :school")
            .param("id", id)
            .param("school", schoolId)
            .query(Long::class.java)
            .optional()
            .orElse(null)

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

    fun cancel(sql: SqlSession, lessonId: Long) {
        sql.sql("update lessons set status = 'cancelled' where id = :id")
            .param("id", lessonId)
            .update()
    }

    fun restore(sql: SqlSession, lessonId: Long) {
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

    fun findMovable(sql: SqlSession, schoolId: Long, id: Long): MovableLesson =
        sql.sql(
            """
            select l.id, l.date, l.start_time, l.duration_min, l.status::text as status, l.room_id, l.teacher_id,
                   l.makeup_for_id is not null as is_makeup, l.moved_from_id,
                   (l.report is not null
                    or exists (select 1 from attendance a where a.lesson_id = l.id and a.status is not null)
                    or exists (select 1 from lessons m where m.makeup_for_id = l.id)) as registered
              from lessons l
             where l.id = :id and l.school_id = :school
               for update of l
            """,
        )
            .param("id", id)
            .param("school", schoolId)
            .query { rs, _ ->
                MovableLesson(
                    id = rs.getLong("id"),
                    date = rs.getObject("date", LocalDate::class.java),
                    startTime = rs.getObject("start_time", LocalTime::class.java),
                    durationMin = rs.getInt("duration_min"),
                    status = rs.getString("status"),
                    roomId = rs.getLong("room_id"),
                    teacherId = rs.getLong("teacher_id"),
                    isMakeup = rs.getBoolean("is_makeup"),
                    movedFromId = rs.getLong("moved_from_id").takeUnless { rs.wasNull() },
                    registered = rs.getBoolean("registered"),
                )
            }
            .optional()
            .orElseThrow { NotFoundException("Aula não encontrada.") }

    fun lockMoves(sql: SqlSession, schoolId: Long) {
        sql.sql("select pg_advisory_xact_lock(hashtextextended(:key, 0))")
            .param("key", "lesson-move:$schoolId")
            .query()
            .singleRow()
    }

    fun studentsOf(sql: SqlSession, lessonId: Long): List<Long> =
        sql.sql("select student_id from attendance where lesson_id = :id order by student_id")
            .param("id", lessonId)
            .query(Long::class.java)
            .list()

    fun hasMove(sql: SqlSession, lessonId: Long): Boolean =
        sql.sql("select exists (select 1 from lessons where moved_from_id = :id)")
            .param("id", lessonId)
            .query(Boolean::class.java)
            .single()

    fun movePair(sql: SqlSession, schoolId: Long, lessonId: Long): MovePair? =
        sql.sql(
            """
            select o.id as original_id, n.id as moved_id
              from lessons n join lessons o on o.id = n.moved_from_id
             where (n.id = :id or o.id = :id) and n.school_id = :school
            """,
        )
            .param("id", lessonId)
            .param("school", schoolId)
            .query { rs, _ -> MovePair(rs.getLong("original_id"), rs.getLong("moved_id")) }
            .optional()
            .orElse(null)

    fun roomExists(sql: SqlSession, schoolId: Long, roomId: Long): Boolean =
        sql.sql("select exists (select 1 from rooms where id = :id and school_id = :school)")
            .param("id", roomId)
            .param("school", schoolId)
            .query(Boolean::class.java)
            .single()

    fun isHoliday(sql: SqlSession, schoolId: Long, date: LocalDate): Boolean =
        sql.sql("select exists (select 1 from holidays where school_id = :school and date = :date)")
            .param("school", schoolId)
            .param("date", date)
            .query(Boolean::class.java)
            .single()

    fun timeTaken(
        sql: SqlSession,
        schoolId: Long,
        slot: TimeSlot,
        teacherId: Long,
        roomId: Long,
        studentIds: List<Long>,
        ignoredLessonId: Long,
    ): String? =
        sql.sql(
            """
            select case
                     when bool_or(busy.teacher_id = :teacher) then 'O professor já tem aula nesse horário.'
                     when bool_or(busy.has_student) then 'Um dos alunos já tem aula nesse horário.'
                     when bool_or(busy.room_id = :room) then 'A sala já está ocupada nesse horário.'
                   end
              from (
                select l.teacher_id, l.room_id,
                       exists (select 1 from attendance a where a.lesson_id = l.id and a.student_id in (:students)) as has_student
                  from lessons l
                 where l.school_id = :school and l.date = :date and l.status <> 'cancelled' and l.id <> :ignored
                   and minute_range(l.start_time, l.duration_min) && minute_range(:start, :duration)
              ) busy
            """,
        )
            .param("school", schoolId)
            .param("date", slot.date)
            .param("start", slot.startTime)
            .param("duration", slot.durationMin)
            .param("teacher", teacherId)
            .param("room", roomId)
            .param("students", studentIds.ifEmpty { listOf(NO_STUDENT) })
            .param("ignored", ignoredLessonId)
            .query(String::class.java)
            .optional()
            .orElse(null)

    fun insertMoved(sql: SqlSession, schoolId: Long, original: MovableLesson, command: MoveCommand): Long {
        val id = sql.sql(
            """
            insert into lessons (school_id, date, teacher_id, room_id, start_time, duration_min, moved_from_id)
            values (:school, :date, :teacher, :room, :start, :duration, :original)
            returning id
            """,
        )
            .param("school", schoolId)
            .param("date", command.date)
            .param("teacher", original.teacherId)
            .param("room", command.roomId)
            .param("start", command.startTime)
            .param("duration", original.durationMin)
            .param("original", original.id)
            .query(Long::class.java)
            .single()
        sql.sql("insert into attendance (lesson_id, student_id) select :moved, student_id from attendance where lesson_id = :original")
            .param("moved", id)
            .param("original", original.id)
            .update()
        return id
    }

    fun reschedule(sql: SqlSession, lessonId: Long, command: MoveCommand) {
        sql.sql("update lessons set date = :date, start_time = :start, room_id = :room where id = :id")
            .param("date", command.date)
            .param("start", command.startTime)
            .param("room", command.roomId)
            .param("id", lessonId)
            .update()
    }

    fun delete(sql: SqlSession, lessonId: Long) {
        sql.sql("delete from lessons where id = :id")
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
        const val NO_STUDENT = 0L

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
