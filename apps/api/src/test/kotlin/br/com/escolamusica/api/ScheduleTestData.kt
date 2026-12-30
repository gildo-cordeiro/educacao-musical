package br.com.escolamusica.api

import org.springframework.jdbc.core.simple.JdbcClient
import java.util.UUID

object ScheduleTestData {

    const val SCHOOL_A = "Educação Musical"
    const val SCHOOL_B = "Escola B"

    private fun school(jdbc: JdbcClient, name: String) =
        jdbc.sql("select id from schools where name = :name").param("name", name).query(Long::class.java).single()

    fun teacher(jdbc: JdbcClient, name: String, school: String = SCHOOL_A): Long =
        jdbc.sql("insert into teachers (name, payout_percentage, school_id) values (:name, 50, :school) returning id")
            .param("name", name).param("school", school(jdbc, school)).query(Long::class.java).single()

    fun teacherOf(jdbc: JdbcClient, user: UUID, school: String = SCHOOL_A): Long =
        jdbc.sql("select id from teachers where profile_id = :user").param("user", user).query(Long::class.java).optional().orElseGet {
            jdbc.sql("insert into teachers (name, payout_percentage, school_id, profile_id) values (:name, 50, :school, :user) returning id")
                .param("name", unique("Prof")).param("school", school(jdbc, school)).param("user", user).query(Long::class.java).single()
        }

    fun room(jdbc: JdbcClient, name: String, school: String = SCHOOL_A): Long =
        jdbc.sql("insert into rooms (name, school_id) values (:name, :school) returning id")
            .param("name", name).param("school", school(jdbc, school)).query(Long::class.java).single()

    fun student(jdbc: JdbcClient, name: String, school: String = SCHOOL_A): Long =
        jdbc.sql("insert into students (name, school_id) values (:name, :school) returning id")
            .param("name", name).param("school", school(jdbc, school)).query(Long::class.java).single()

    fun instrument(jdbc: JdbcClient, school: String = SCHOOL_A): Long {
        val id = school(jdbc, school)
        return jdbc.sql("select id from instruments where school_id = :school limit 1").param("school", id)
            .query(Long::class.java).optional().orElseGet {
                jdbc.sql("insert into instruments (name, school_id) values ('Violão', :school) returning id")
                    .param("school", id).query(Long::class.java).single()
            }
    }

    fun plan(jdbc: JdbcClient, name: String, classesPerWeek: Int, school: String = SCHOOL_A): Long =
        jdbc.sql(
            """
            insert into plans (name, classes_per_week, drums_price, standard_price, school_id)
            values (:name, :perWeek, 100, 100, :school) returning id
            """,
        )
            .param("name", name).param("perWeek", classesPerWeek).param("school", school(jdbc, school))
            .query(Long::class.java).single()

    fun slot(
        jdbc: JdbcClient,
        teacher: Long,
        room: Long,
        weekday: Int,
        start: String,
        kind: String = "individual",
        capacity: Int = 1,
        active: Boolean = true,
    ): Long =
        jdbc.sql(
            """
            insert into slots (teacher_id, room_id, weekday, start_time, kind, capacity, active, school_id)
            values (:teacher, :room, :weekday, cast(:start as time), cast(:kind as slot_kind), :capacity, :active,
                    (select school_id from teachers where id = :teacher)) returning id
            """,
        )
            .param("teacher", teacher).param("room", room).param("weekday", weekday).param("start", start)
            .param("kind", kind).param("capacity", capacity).param("active", active)
            .query(Long::class.java).single()

    fun enroll(
        jdbc: JdbcClient,
        student: Long,
        teacher: Long,
        plan: Long,
        vararg slots: Long,
        status: String = "active",
        school: String = SCHOOL_A,
    ): Long {
        val enrollment = jdbc.sql(
            """
            insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, start_date, due_day, status, school_id)
            values (:student, :instrument, :teacher, :plan, 100, current_date, 10, cast(:status as enrollment_status), :school)
            returning id
            """,
        )
            .param("student", student).param("instrument", instrument(jdbc, school)).param("teacher", teacher)
            .param("plan", plan).param("status", status).param("school", school(jdbc, school))
            .query(Long::class.java).single()
        slots.forEach {
            jdbc.sql("insert into enrollment_slots (enrollment_id, slot_id) values (:e, :s)").param("e", enrollment).param("s", it).update()
        }
        return enrollment
    }

    fun unique(prefix: String) = "$prefix ${UUID.randomUUID().toString().take(8)}"
}
