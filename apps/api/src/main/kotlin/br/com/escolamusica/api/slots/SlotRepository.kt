package br.com.escolamusica.api.slots

import br.com.escolamusica.api.shared.database.UserSql
import org.springframework.stereotype.Repository
import java.time.LocalTime

@Repository
class SlotRepository {

    fun lock(sql: UserSql, schoolId: Long, id: Long): SlotRecord? =
        sql.sql(
            """
            select id, teacher_id, room_id, weekday, start_time, duration_min, capacity, active
              from slots where id = :id and school_id = :school for update
            """,
        )
            .param("id", id)
            .param("school", schoolId)
            .query { rs, _ ->
                SlotRecord(
                    id = rs.getLong("id"),
                    teacherId = rs.getLong("teacher_id"),
                    roomId = rs.getLong("room_id"),
                    weekday = rs.getInt("weekday"),
                    startTime = rs.getObject("start_time", LocalTime::class.java),
                    durationMin = rs.getInt("duration_min"),
                    capacity = rs.getInt("capacity"),
                    active = rs.getBoolean("active"),
                )
            }
            .optional()
            .orElse(null)

    fun teacherExists(sql: UserSql, schoolId: Long, id: Long): Boolean =
        sql.sql("select exists (select 1 from teachers where id = :id and school_id = :school)")
            .param("id", id)
            .param("school", schoolId)
            .query(Boolean::class.java)
            .single()

    fun roomExists(sql: UserSql, schoolId: Long, id: Long): Boolean =
        sql.sql("select exists (select 1 from rooms where id = :id and school_id = :school)")
            .param("id", id)
            .param("school", schoolId)
            .query(Boolean::class.java)
            .single()

    fun takenSpots(sql: UserSql, schoolId: Long, slotId: Long, exceptEnrollment: Long): Int =
        sql.sql(
            """
            select count(*) from enrollment_slots es join enrollments e on e.id = es.enrollment_id
             where es.slot_id = :slot and e.school_id = :school and e.status = 'active' and e.id <> :except
            """,
        )
            .param("slot", slotId)
            .param("school", schoolId)
            .param("except", exceptEnrollment)
            .query(Int::class.java)
            .single()

    fun bookedSpansOfStudent(sql: UserSql, schoolId: Long, studentId: Long, weekday: Int, exceptEnrollment: Long): List<BookedSpan> =
        sql.sql(
            """
            select x.start_time, x.duration_min
              from enrollment_slots es
              join enrollments o on o.id = es.enrollment_id
              join slots x on x.id = es.slot_id
             where o.student_id = :student and o.school_id = :school and o.status = 'active' and o.id <> :except
               and x.weekday = :weekday
            """,
        )
            .param("student", studentId)
            .param("school", schoolId)
            .param("except", exceptEnrollment)
            .param("weekday", weekday)
            .query { rs, _ -> BookedSpan(rs.getObject("start_time", LocalTime::class.java), rs.getInt("duration_min")) }
            .list()

    fun insert(sql: UserSql, slot: SaveSlot): Long =
        sql.sql(
            """
            insert into slots (teacher_id, room_id, weekday, start_time, duration_min, kind, capacity, active)
            values (:teacher, :room, :weekday, :start, :duration, cast(:kind as slot_kind), :capacity, :active)
            returning id
            """,
        )
            .param("teacher", slot.teacherId)
            .param("room", slot.roomId)
            .param("weekday", slot.weekday)
            .param("start", slot.startTime)
            .param("duration", slot.durationMin ?: DEFAULT_DURATION_MIN)
            .param("kind", slot.kind.value)
            .param("capacity", slot.capacity)
            .param("active", slot.active)
            .query(Long::class.java)
            .single()

    fun update(sql: UserSql, schoolId: Long, id: Long, slot: SaveSlot, durationMin: Int) {
        sql.sql(
            """
            update slots set teacher_id = :teacher, room_id = :room, weekday = :weekday, start_time = :start,
                   duration_min = :duration, kind = cast(:kind as slot_kind), capacity = :capacity, active = :active
             where id = :id and school_id = :school
            """,
        )
            .param("teacher", slot.teacherId)
            .param("room", slot.roomId)
            .param("weekday", slot.weekday)
            .param("start", slot.startTime)
            .param("duration", durationMin)
            .param("kind", slot.kind.value)
            .param("capacity", slot.capacity)
            .param("active", slot.active)
            .param("id", id)
            .param("school", schoolId)
            .update()
    }

    fun delete(sql: UserSql, schoolId: Long, id: Long) {
        sql.sql("delete from slots where id = :id and school_id = :school")
            .param("id", id)
            .param("school", schoolId)
            .update()
    }

    companion object {
        const val DEFAULT_DURATION_MIN = 60
        const val NO_ENROLLMENT = 0L
    }
}
