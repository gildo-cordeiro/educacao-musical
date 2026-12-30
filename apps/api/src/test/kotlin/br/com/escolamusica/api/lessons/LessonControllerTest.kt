package br.com.escolamusica.api.lessons

import br.com.escolamusica.api.shared.time.TimeConfig
import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.ScheduleTestData
import br.com.escolamusica.api.ScheduleTestData.unique
import org.junit.jupiter.api.Test
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.post
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.ZoneId
import java.util.UUID

class LessonControllerTest : ApiTestBase() {

    private val nextMonday: LocalDate = LocalDate.now(ZoneId.of(TimeConfig.SCHOOL_ZONE)).plusDays(7).with(DayOfWeek.MONDAY).let {
        if (it.isBefore(LocalDate.now(ZoneId.of(TimeConfig.SCHOOL_ZONE)).plusDays(1))) it.plusDays(7) else it
    }

    private fun generate(user: UUID?, date: LocalDate): ResultActionsDsl = mockMvc.post("/lessons/generate?date=$date") {
        if (user != null) header("Authorization", "Bearer ${token(sub = user)}")
    }

    private fun lessonId(slot: Long, date: LocalDate): Long? =
        jdbc.sql("select id from lessons where slot_id = :s and date = :d").param("s", slot).param("d", date)
            .query(Long::class.java).optional().orElse(null)

    private fun roster(lesson: Long): List<String> =
        jdbc.sql("select s.name from attendance a join students s on s.id = a.student_id where a.lesson_id = :l order by s.name")
            .param("l", lesson).query(String::class.java).list()

    @Test
    fun `opening a day creates a lesson per slot with students and is repeatable`() {
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val plan = ScheduleTestData.plan(jdbc, unique("Plano"), 1)
        val busy = ScheduleTestData.slot(jdbc, teacher, room, 1, "14:00")
        val empty = ScheduleTestData.slot(jdbc, teacher, room, 1, "16:00")
        val tuesday = ScheduleTestData.slot(jdbc, teacher, room, 2, "14:00")
        val student = unique("Aluno")
        ScheduleTestData.enroll(jdbc, ScheduleTestData.student(jdbc, student), teacher, plan, busy, tuesday)
        generate(OWNER, nextMonday).andExpect {
            status { isOk() }
            jsonPath("$.created") { isNumber() }
        }
        val lesson = lessonId(busy, nextMonday) ?: error("lesson not created")
        check(roster(lesson) == listOf(student))
        check(lessonId(empty, nextMonday) == null)
        check(lessonId(tuesday, nextMonday) == null)
        check(jdbc.sql("select status::text from attendance where lesson_id = :l").param("l", lesson).query(String::class.java).optional().isEmpty)
        generate(OWNER, nextMonday).andExpect { jsonPath("$.created") { value(0) } }
    }

    @Test
    fun `students who join or leave are followed on upcoming days`() {
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val plan = ScheduleTestData.plan(jdbc, unique("Plano"), 1)
        val group = ScheduleTestData.slot(jdbc, teacher, room, 1, "18:00", kind = "group", capacity = 3)
        val bia = unique("Bia")
        val caio = unique("Caio")
        val biaEnrollment = ScheduleTestData.enroll(jdbc, ScheduleTestData.student(jdbc, bia), teacher, plan, group)
        generate(OWNER, nextMonday)
        val lesson = lessonId(group, nextMonday) ?: error("lesson not created")
        check(roster(lesson) == listOf(bia))

        ScheduleTestData.enroll(jdbc, ScheduleTestData.student(jdbc, caio), teacher, plan, group)
        generate(OWNER, nextMonday)
        check(roster(lesson) == listOf(bia, caio).sorted())

        jdbc.sql("update enrollments set status = 'ended' where id = :e").param("e", biaEnrollment).update()
        generate(OWNER, nextMonday)
        check(roster(lesson) == listOf(caio))
    }

    @Test
    fun `a lesson left without students is removed unless someone was marked`() {
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val plan = ScheduleTestData.plan(jdbc, unique("Plano"), 1)
        val gone = ScheduleTestData.slot(jdbc, teacher, room, 1, "09:00")
        val kept = ScheduleTestData.slot(jdbc, teacher, room, 1, "11:00")
        val goneEnrollment = ScheduleTestData.enroll(jdbc, ScheduleTestData.student(jdbc, unique("Aluno")), teacher, plan, gone)
        val keptEnrollment = ScheduleTestData.enroll(jdbc, ScheduleTestData.student(jdbc, unique("Aluno")), teacher, plan, kept)
        generate(OWNER, nextMonday)
        val keptLesson = lessonId(kept, nextMonday) ?: error("lesson not created")
        jdbc.sql("update attendance set status = 'present' where lesson_id = :l").param("l", keptLesson).update()
        jdbc.sql("update enrollments set status = 'ended' where id in (:a, :b)").param("a", goneEnrollment).param("b", keptEnrollment).update()
        generate(OWNER, nextMonday)
        check(lessonId(gone, nextMonday) == null)
        check(lessonId(kept, nextMonday) == keptLesson)
        check(roster(keptLesson).size == 1)
    }

    @Test
    fun `past days get lessons for students already enrolled but keep who they had`() {
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val plan = ScheduleTestData.plan(jdbc, unique("Plano"), 1)
        val slot = ScheduleTestData.slot(jdbc, teacher, room, 1, "08:00")
        val enrollment = ScheduleTestData.enroll(jdbc, ScheduleTestData.student(jdbc, unique("Aluno")), teacher, plan, slot)
        jdbc.sql("update enrollments set start_date = current_date - 60, created_at = now() - interval '60 days' where id = :e").param("e", enrollment).update()
        val pastMonday = nextMonday.minusDays(28)
        generate(OWNER, pastMonday)
        val lesson = lessonId(slot, pastMonday) ?: error("lesson not created")
        jdbc.sql("update enrollments set status = 'ended' where id = :e").param("e", enrollment).update()
        generate(OWNER, pastMonday)
        check(lessonId(slot, pastMonday) == lesson)
        check(roster(lesson).size == 1)
    }

    @Test
    fun `no lessons exist before an enrollment was registered`() {
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val plan = ScheduleTestData.plan(jdbc, unique("Plano"), 1)
        val slot = ScheduleTestData.slot(jdbc, teacher, room, 1, "07:00")
        ScheduleTestData.enroll(jdbc, ScheduleTestData.student(jdbc, unique("Aluno")), teacher, plan, slot)
        generate(OWNER, nextMonday.minusDays(28))
        check(lessonId(slot, nextMonday.minusDays(28)) == null)
    }

    @Test
    fun `a teacher opening a day creates the lessons of their school and nothing of another school`() {
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val plan = ScheduleTestData.plan(jdbc, unique("Plano"), 1)
        val slot = ScheduleTestData.slot(jdbc, teacher, room, 1, "06:00")
        ScheduleTestData.enroll(jdbc, ScheduleTestData.student(jdbc, unique("Aluno")), teacher, plan, slot)
        val teacherB = ScheduleTestData.teacher(jdbc, unique("ProfB"), ScheduleTestData.SCHOOL_B)
        val roomB = ScheduleTestData.room(jdbc, unique("SalaB"), ScheduleTestData.SCHOOL_B)
        val planB = ScheduleTestData.plan(jdbc, unique("PlanoB"), 1, ScheduleTestData.SCHOOL_B)
        val slotB = ScheduleTestData.slot(jdbc, teacherB, roomB, 1, "06:00")
        ScheduleTestData.enroll(jdbc, ScheduleTestData.student(jdbc, unique("AlunoB"), ScheduleTestData.SCHOOL_B), teacherB, planB, slotB, school = ScheduleTestData.SCHOOL_B)
        generate(TEACHER, nextMonday).andExpect { status { isOk() } }
        check(lessonId(slot, nextMonday) != null)
        check(lessonId(slotB, nextMonday) == null)
        generate(OWNER_B, nextMonday).andExpect { status { isOk() } }
        check(lessonId(slotB, nextMonday) != null)
    }

    @Test
    fun `a login without a role or a bad date is refused`() {
        generate(NO_SCHOOL, nextMonday).andExpect { status { isForbidden() } }
        generate(null, nextMonday).andExpect { status { isUnauthorized() } }
        mockMvc.post("/lessons/generate?date=ontem") { header("Authorization", "Bearer ${token(sub = OWNER)}") }
            .andExpect { status { isBadRequest() } }
    }
}
