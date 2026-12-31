package br.com.escolamusica.api.lessons

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.ScheduleTestData
import br.com.escolamusica.api.ScheduleTestData.unique
import br.com.escolamusica.api.shared.time.TimeConfig
import com.jayway.jsonpath.JsonPath
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.delete
import org.springframework.test.web.servlet.get
import org.springframework.test.web.servlet.post
import org.springframework.test.web.servlet.put
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.ZoneId
import java.util.UUID

class LessonWriteTest : ApiTestBase() {

    private val today: LocalDate = LocalDate.now(ZoneId.of(TimeConfig.SCHOOL_ZONE))
    private val pastMonday: LocalDate = today.minusDays(14).with(DayOfWeek.MONDAY)
    private val futureMonday: LocalDate = today.plusDays(8).with(DayOfWeek.MONDAY)
    private val futureTuesday: LocalDate = futureMonday.plusDays(1)

    private fun get(user: UUID, from: LocalDate, to: LocalDate = from): ResultActionsDsl = mockMvc.get("/lessons?from=$from&to=$to") {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    private fun send(method: String, user: UUID, path: String, json: String? = null): ResultActionsDsl {
        val auth = "Bearer ${token(sub = user)}"
        return when (method) {
            "post" -> mockMvc.post(path) { header("Authorization", auth); contentType = MediaType.APPLICATION_JSON; content = json }
            "put" -> mockMvc.put(path) { header("Authorization", auth); contentType = MediaType.APPLICATION_JSON; content = json }
            else -> mockMvc.delete(path) { header("Authorization", auth) }
        }
    }

    private class Setup(val teacher: Long, val room: Long, val slot: Long, val student: Long, val studentName: String)

    private fun setup(weekday: Int, start: String, teacherLogin: UUID? = TEACHER, sharedTeacher: Long? = null): Setup {
        val teacher = if (sharedTeacher != null) sharedTeacher else if (teacherLogin != null) ScheduleTestData.teacherOf(jdbc, teacherLogin) else ScheduleTestData.teacher(jdbc, unique("Prof"))
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val plan = ScheduleTestData.plan(jdbc, unique("Plano"), 1)
        val slot = ScheduleTestData.slot(jdbc, teacher, room, weekday, start)
        val name = unique("Aluno")
        val student = ScheduleTestData.student(jdbc, name)
        val enrollment = ScheduleTestData.enroll(jdbc, student, teacher, plan, slot)
        jdbc.sql("update enrollments set start_date = current_date - 60, created_at = now() - interval '60 days' where id = :e").param("e", enrollment).update()
        return Setup(teacher, room, slot, student, name)
    }

    private fun lessonOf(slot: Long, date: LocalDate): Long {
        get(OWNER, date)
        return jdbc.sql("select id from lessons where slot_id = :s and date = :d").param("s", slot).param("d", date).query(Long::class.java).single()
    }

    private fun status(lesson: Long): String =
        jdbc.sql("select status::text from lessons where id = :l").param("l", lesson).query(String::class.java).single()

    private fun record(lesson: Long, student: Long, status: String) = """{"report":"Trabalhamos escalas","attendance":[{"studentId":$student,"status":"$status","note":"ok"}]}"""

    @Test
    fun `listing a period opens its days and returns lessons with their students`() {
        val s = setup(1, "10:00")
        val body = get(OWNER, pastMonday, pastMonday.plusDays(6)).andExpect { status { isOk() } }.andReturn().response.contentAsString
        val lesson = jdbc.sql("select id from lessons where slot_id = :s and date = :d").param("s", s.slot).param("d", pastMonday).query(Long::class.java).single()
        val names = JsonPath.read<List<String>>(body, "$.lessons[?(@.id == $lesson)].attendance[0].studentName")
        check(names == listOf(s.studentName)) { "unexpected students: $names" }
    }

    @Test
    fun `a teacher sees only their own lessons`() {
        val mine = setup(1, "11:00")
        val other = setup(1, "11:00", teacherLogin = OTHER_TEACHER)
        val body = get(TEACHER, pastMonday).andExpect { status { isOk() } }.andReturn().response.contentAsString
        val ids = JsonPath.read<List<Number>>(body, "$.lessons[*].id").map { it.toLong() }
        val myLesson = jdbc.sql("select id from lessons where slot_id = :s and date = :d").param("s", mine.slot).param("d", pastMonday).query(Long::class.java).single()
        val otherLesson = jdbc.sql("select id from lessons where slot_id = :s and date = :d").param("s", other.slot).param("d", pastMonday).query(Long::class.java).single()
        check(myLesson in ids) { "own lesson missing" }
        check(otherLesson !in ids) { "another teacher's lesson leaked" }
    }

    @Test
    fun `a teacher still sees the attendance of a student whose enrollment ended`() {
        val s = setup(0, "13:15")
        val day = pastMonday.minusDays(1)
        val lesson = lessonOf(s.slot, day)
        jdbc.sql("update enrollments set status = 'ended' where student_id = :s").param("s", s.student).update()
        val body = get(TEACHER, day).andExpect { status { isOk() } }.andReturn().response.contentAsString
        val rows = JsonPath.read<List<Number>>(body, "$.lessons[?(@.id == $lesson)].attendance[*].studentId").map { it.toLong() }
        check(rows == listOf(s.student)) { "unexpected attendance: $rows" }
    }

    @Test
    fun `a period longer than a month or backwards is refused`() {
        get(OWNER, pastMonday, pastMonday.plusDays(40)).andExpect { status { isBadRequest() } }
        get(OWNER, pastMonday, pastMonday.minusDays(1)).andExpect { status { isBadRequest() } }
    }

    @Test
    fun `saving the record marks attendance and holds the lesson`() {
        val s = setup(1, "12:00")
        val lesson = lessonOf(s.slot, pastMonday)
        send("put", TEACHER, "/lessons/$lesson/record", record(lesson, s.student, "present")).andExpect { status { isOk() } }
        check(status(lesson) == "held")
        val saved = jdbc.sql("select status::text from attendance where lesson_id = :l and student_id = :s").param("l", lesson).param("s", s.student)
            .query(String::class.java).single()
        check(saved == "present")
        val report = jdbc.sql("select report from lessons where id = :l").param("l", lesson).query(String::class.java).single()
        check(report == "Trabalhamos escalas")
    }

    @Test
    fun `attendance cannot be marked before the day of the lesson`() {
        val s = setup(1, "13:00")
        val lesson = lessonOf(s.slot, futureMonday)
        send("put", OWNER, "/lessons/$lesson/record", record(lesson, s.student, "present")).andExpect { status { isUnprocessableEntity() } }
    }

    @Test
    fun `another teacher cannot record a lesson`() {
        val s = setup(1, "14:00")
        ScheduleTestData.teacherOf(jdbc, OTHER_TEACHER)
        val lesson = lessonOf(s.slot, pastMonday)
        send("put", OTHER_TEACHER, "/lessons/$lesson/record", record(lesson, s.student, "present")).andExpect { status { isNotFound() } }
        send("put", OWNER, "/lessons/99999999/record", """{"attendance":[]}""").andExpect { status { isNotFound() } }
    }

    @Test
    fun `an invalid attendance status is refused`() {
        val s = setup(1, "15:00")
        val lesson = lessonOf(s.slot, pastMonday)
        send("put", OWNER, "/lessons/$lesson/record", record(lesson, s.student, "talvez")).andExpect { status { isBadRequest() } }
    }

    @Test
    fun `only the owner cancels and restores a lesson`() {
        val s = setup(1, "16:00")
        val lesson = lessonOf(s.slot, futureMonday)
        send("put", TEACHER, "/lessons/$lesson/status", """{"cancelled":true}""").andExpect { status { isForbidden() } }
        send("put", OWNER, "/lessons/$lesson/status", """{"cancelled":true}""").andExpect { status { isOk() } }
        check(status(lesson) == "cancelled")
        send("put", OWNER, "/lessons/$lesson/status", """{"cancelled":false}""").andExpect { status { isOk() } }
        check(status(lesson) == "scheduled")
    }

    @Test
    fun `a missed lesson with makeup gets a makeup that can be moved and removed`() {
        val s = setup(1, "17:00")
        val lesson = lessonOf(s.slot, pastMonday)
        send("put", TEACHER, "/lessons/$lesson/record", record(lesson, s.student, "absent_makeup")).andExpect { status { isOk() } }
        val request = """{"studentId":${s.student},"date":"$futureTuesday","startTime":"09:00","roomId":${s.room}}"""
        val created = send("post", TEACHER, "/lessons/$lesson/makeup", request).andExpect { status { isCreated() } }.andReturn().response.contentAsString
        val makeup = JsonPath.read<Number>(created, "$.id").toLong()
        val listed = get(OWNER, futureTuesday).andReturn().response.contentAsString
        val makeupIds = JsonPath.read<List<Number>>(listed, "$.lessons[?(@.makeupForDate == '$pastMonday')].id").map { it.toLong() }
        check(makeup in makeupIds) { "makeup not listed: $makeupIds" }
        val original = JsonPath.read<List<Number>>(get(OWNER, pastMonday).andReturn().response.contentAsString, "$.lessons[?(@.id == $lesson)].attendance[0].makeup.lessonId")
        check(original.map { it.toLong() } == listOf(makeup)) { "makeup missing on the missed lesson: $original" }
        val moved = """{"studentId":${s.student},"date":"$futureTuesday","startTime":"10:00","roomId":${s.room}}"""
        send("post", OWNER, "/lessons/$lesson/makeup", moved).andExpect { status { isCreated() } }
        send("delete", OWNER, "/lessons/$lesson/makeup/${s.student}").andExpect { status { isNoContent() } }
        check(jdbc.sql("select count(*) from lessons where makeup_for_id = :l").param("l", lesson).query(Long::class.java).single() == 0L)
        send("delete", OWNER, "/lessons/$lesson/makeup/${s.student}").andExpect { status { isUnprocessableEntity() } }
    }

    @Test
    fun `a makeup needs a missed lesson and another teacher cannot schedule it`() {
        val s = setup(1, "18:00")
        ScheduleTestData.teacherOf(jdbc, OTHER_TEACHER)
        val lesson = lessonOf(s.slot, pastMonday)
        val request = """{"studentId":${s.student},"date":"$futureTuesday","startTime":"09:00","roomId":${s.room}}"""
        send("post", OWNER, "/lessons/$lesson/makeup", request).andExpect { status { isUnprocessableEntity() } }
        send("post", OTHER_TEACHER, "/lessons/$lesson/makeup", request).andExpect { status { isNotFound() } }
        send("post", OWNER, "/lessons/$lesson/makeup", """{"studentId":${s.student},"date":"amanhã","startTime":"09:00","roomId":${s.room}}""")
            .andExpect { status { isBadRequest() } }
    }

    private val farWednesday: LocalDate = futureMonday.plusDays(16)
    private val farThursday: LocalDate = futureMonday.plusDays(17)

    private fun move(user: UUID, lesson: Long, date: LocalDate, start: String, room: Long): ResultActionsDsl =
        send("post", user, "/lessons/$lesson/move", """{"date":"$date","startTime":"$start","roomId":$room}""")

    private fun movedOf(original: Long): Long =
        jdbc.sql("select id from lessons where moved_from_id = :o").param("o", original).query(Long::class.java).single()

    private fun countMoved(original: Long): Long =
        jdbc.sql("select count(*) from lessons where moved_from_id = :o").param("o", original).query(Long::class.java).single()

    @Test
    fun `moving a lesson cancels the original day and creates a lesson with the same students`() {
        val s = setup(1, "09:00", teacherLogin = null)
        val lesson = lessonOf(s.slot, futureMonday)
        move(OWNER, lesson, futureTuesday, "06:30", s.room).andExpect { status { isOk() } }
        check(status(lesson) == "cancelled")
        val moved = movedOf(lesson)
        val row = jdbc.sql("select date, start_time::text as start, room_id, slot_id, teacher_id from lessons where id = :l").param("l", moved).query { rs, _ ->
            listOf(rs.getString("date"), rs.getString("start"), rs.getLong("room_id").toString(), rs.getObject("slot_id")?.toString(), rs.getLong("teacher_id").toString())
        }.single()
        check(row.take(3) == listOf(futureTuesday.toString(), "06:30:00", s.room.toString()) && row[3] == null) { "unexpected moved lesson: $row" }
        val students = jdbc.sql("select student_id from attendance where lesson_id = :l").param("l", moved).query(Long::class.java).list()
        check(students == listOf(s.student)) { "students not copied: $students" }

        val original = get(OWNER, futureMonday).andReturn().response.contentAsString
        check(JsonPath.read<List<String>>(original, "$.lessons[?(@.id == $lesson)].movedToDate") == listOf(futureTuesday.toString()))
        check(JsonPath.read<List<String>>(original, "$.lessons[?(@.id == $lesson)].status") == listOf("cancelled"))
        val target = get(OWNER, futureTuesday).andReturn().response.contentAsString
        check(JsonPath.read<List<String>>(target, "$.lessons[?(@.id == $moved)].movedFromDate") == listOf(futureMonday.toString()))
        check(jdbc.sql("select count(*) from lessons where slot_id = :s and date = :d").param("s", s.slot).param("d", futureMonday).query(Long::class.java).single() == 1L)
    }

    @Test
    fun `a moved lesson can be moved again and keeps pointing to the original day`() {
        val s = setup(1, "08:00", teacherLogin = null)
        val lesson = lessonOf(s.slot, futureMonday)
        move(OWNER, lesson, futureTuesday, "06:30", s.room).andExpect { status { isOk() } }
        val moved = movedOf(lesson)
        move(OWNER, moved, farWednesday, "07:00", s.room).andExpect { status { isOk() } }
        check(movedOf(lesson) == moved)
        val date = jdbc.sql("select date from lessons where id = :l").param("l", moved).query(LocalDate::class.java).single()
        check(date == farWednesday)
        check(status(lesson) == "cancelled")
        move(OWNER, moved, farWednesday, "07:00", s.room).andExpect { status { isUnprocessableEntity() } }
    }

    @Test
    fun `undoing a move brings back the original lesson from either of the two`() {
        val s = setup(1, "07:00", teacherLogin = null)
        val lesson = lessonOf(s.slot, futureMonday)
        move(OWNER, lesson, futureTuesday, "06:30", s.room).andExpect { status { isOk() } }
        val moved = movedOf(lesson)
        send("delete", OWNER, "/lessons/$moved/move").andExpect { status { isNoContent() } }
        check(status(lesson) == "scheduled")
        check(countMoved(lesson) == 0L)
        send("delete", OWNER, "/lessons/$lesson/move").andExpect { status { isUnprocessableEntity() } }

        move(OWNER, lesson, futureTuesday, "06:30", s.room).andExpect { status { isOk() } }
        send("delete", OWNER, "/lessons/$lesson/move").andExpect { status { isNoContent() } }
        check(status(lesson) == "scheduled")
        check(countMoved(lesson) == 0L)
    }

    @Test
    fun `a lesson that was moved cannot be cancelled or restored until the move is undone`() {
        val s = setup(1, "06:00", teacherLogin = null)
        val lesson = lessonOf(s.slot, futureMonday)
        move(OWNER, lesson, futureTuesday, "06:30", s.room).andExpect { status { isOk() } }
        send("put", OWNER, "/lessons/$lesson/status", """{"cancelled":false}""").andExpect { status { isUnprocessableEntity() } }
        check(status(lesson) == "cancelled")
    }

    @Test
    fun `a teacher moves their own lesson and another teacher cannot`() {
        val s = setup(3, "05:00")
        ScheduleTestData.teacherOf(jdbc, OTHER_TEACHER)
        val lesson = lessonOf(s.slot, futureMonday.plusDays(2))
        move(OTHER_TEACHER, lesson, farThursday, "05:00", s.room).andExpect { status { isNotFound() } }
        check(countMoved(lesson) == 0L)
        move(TEACHER, lesson, farThursday, "05:00", s.room).andExpect { status { isOk() } }
        check(status(lesson) == "cancelled")
        send("delete", OTHER_TEACHER, "/lessons/$lesson/move").andExpect { status { isNotFound() } }
        send("delete", TEACHER, "/lessons/${movedOf(lesson)}/move").andExpect { status { isNoContent() } }
        check(status(lesson) == "scheduled")
    }

    @Test
    fun `a lesson cannot move onto a teacher or a room that is busy`() {
        val busy = setup(1, "19:00", teacherLogin = null)
        lessonOf(busy.slot, futureMonday)
        val sameTeacher = setup(2, "20:00", sharedTeacher = busy.teacher)
        val teacherLesson = lessonOf(sameTeacher.slot, futureTuesday)
        move(OWNER, teacherLesson, futureMonday, "19:30", sameTeacher.room).andExpect { status { isUnprocessableEntity() } }

        val otherTeacher = setup(2, "21:00", teacherLogin = null)
        val roomLesson = lessonOf(otherTeacher.slot, futureTuesday)
        move(OWNER, roomLesson, futureMonday, "19:30", busy.room).andExpect { status { isUnprocessableEntity() } }
        check(countMoved(roomLesson) == 0L && status(roomLesson) == "scheduled")
        move(OWNER, roomLesson, futureMonday, "20:00", busy.room).andExpect { status { isOk() } }
    }

    @Test
    fun `a lesson cannot move onto a time where one of its students already has a lesson`() {
        val first = setup(1, "23:00", teacherLogin = null)
        val secondTeacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val secondRoom = ScheduleTestData.room(jdbc, unique("Sala"))
        val secondSlot = ScheduleTestData.slot(jdbc, secondTeacher, secondRoom, 2, "23:00")
        val enrollment = ScheduleTestData.enroll(jdbc, first.student, secondTeacher, ScheduleTestData.plan(jdbc, unique("Plano"), 1), secondSlot)
        jdbc.sql("update enrollments set start_date = current_date - 60, created_at = now() - interval '60 days' where id = :e").param("e", enrollment).update()
        lessonOf(first.slot, futureMonday)
        val lesson = lessonOf(secondSlot, futureTuesday)
        move(OWNER, lesson, futureMonday, "23:00", secondRoom).andExpect { status { isUnprocessableEntity() } }
        check(countMoved(lesson) == 0L)
    }

    @Test
    fun `undoing a move is refused when the moved lesson was recorded, the original time is taken or the day became a holiday`() {
        val recorded = setup(1, "00:30", teacherLogin = null)
        val recordedLesson = lessonOf(recorded.slot, futureMonday)
        move(OWNER, recordedLesson, futureTuesday, "00:30", recorded.room).andExpect { status { isOk() } }
        jdbc.sql("update lessons set report = 'Registrada' where id = :l").param("l", movedOf(recordedLesson)).update()
        send("delete", OWNER, "/lessons/$recordedLesson/move").andExpect { status { isUnprocessableEntity() } }
        check(status(recordedLesson) == "cancelled")

        val taken = setup(1, "00:00", teacherLogin = null)
        val takenLesson = lessonOf(taken.slot, futureMonday)
        move(OWNER, takenLesson, futureTuesday, "00:00", taken.room).andExpect { status { isOk() } }
        jdbc.sql(
            """
            insert into lessons (school_id, date, teacher_id, room_id, start_time, duration_min)
            select school_id, date, teacher_id, room_id, start_time, duration_min from lessons where id = :l
            """,
        ).param("l", takenLesson).update()
        send("delete", OWNER, "/lessons/$takenLesson/move").andExpect { status { isUnprocessableEntity() } }
        check(countMoved(takenLesson) == 1L)

        val holiday = setup(1, "01:30", teacherLogin = null)
        val nextMonday = futureMonday.plusDays(7)
        val holidayLesson = lessonOf(holiday.slot, nextMonday)
        move(OWNER, holidayLesson, futureTuesday, "01:30", holiday.room).andExpect { status { isOk() } }
        send("put", OWNER, "/holidays/$nextMonday", """{"name":"Feriado novo"}""").andExpect { status { isNoContent() } }
        send("delete", OWNER, "/lessons/$holidayLesson/move").andExpect { status { isUnprocessableEntity() } }
        send("delete", OWNER, "/holidays/$nextMonday").andExpect { status { isNoContent() } }
        send("delete", OWNER, "/lessons/$holidayLesson/move").andExpect { status { isNoContent() } }
    }

    @Test
    fun `another school cannot move or undo the move of a lesson and a room of another school is not found`() {
        val s = setup(1, "02:30", teacherLogin = null)
        val lesson = lessonOf(s.slot, futureMonday)
        move(OWNER_B, lesson, futureTuesday, "02:30", s.room).andExpect { status { isNotFound() } }
        val roomB = jdbc.sql("select id from rooms where name = 'Sala B'").query(Long::class.java).single()
        move(OWNER, lesson, futureTuesday, "02:30", roomB).andExpect { status { isNotFound() } }
        move(OWNER, lesson, futureTuesday, "02:30", s.room).andExpect { status { isOk() } }
        send("delete", OWNER_B, "/lessons/$lesson/move").andExpect { status { isNotFound() } }
    }

    @Test
    fun `a lesson cannot move more than a year ahead and a teacher can change the room`() {
        val s = setup(1, "03:30", teacherLogin = null)
        val lesson = lessonOf(s.slot, futureMonday)
        move(OWNER, lesson, today.plusYears(1).plusDays(1), "10:00", s.room).andExpect { status { isUnprocessableEntity() } }

        val mine = setup(3, "03:30")
        val otherRoom = ScheduleTestData.room(jdbc, unique("Sala"))
        val teacherLesson = lessonOf(mine.slot, futureMonday.plusDays(2))
        move(TEACHER, teacherLesson, futureMonday.plusDays(2), "03:30", otherRoom).andExpect { status { isOk() } }
        val room = jdbc.sql("select room_id from lessons where id = :l").param("l", movedOf(teacherLesson)).query(Long::class.java).single()
        check(room == otherRoom)
    }

    @Test
    fun `a lesson can move within its own time without clashing with itself`() {
        val s = setup(1, "22:00", teacherLogin = null)
        val lesson = lessonOf(s.slot, futureMonday)
        move(OWNER, lesson, futureMonday, "22:30", s.room).andExpect { status { isOk() } }
        check(status(lesson) == "cancelled")
    }

    @Test
    fun `a lesson cannot move to the past, to a holiday, to the same place or when it was already recorded`() {
        val s = setup(1, "04:00", teacherLogin = null)
        val lesson = lessonOf(s.slot, futureMonday)
        move(OWNER, lesson, today.minusDays(1), "10:00", s.room).andExpect { status { isUnprocessableEntity() } }
        move(OWNER, lesson, futureMonday, "04:00", s.room).andExpect { status { isUnprocessableEntity() } }
        val holiday = today.plusDays(300)
        send("put", OWNER, "/holidays/$holiday", """{"name":"Feriado"}""").andExpect { status { isNoContent() } }
        move(OWNER, lesson, holiday, "10:00", s.room).andExpect { status { isUnprocessableEntity() } }
        move(OWNER, lesson, futureTuesday, "04:00", 99999999).andExpect { status { isNotFound() } }
        send("post", OWNER, "/lessons/$lesson/move", """{"date":"amanhã","startTime":"10:00","roomId":${s.room}}""").andExpect { status { isBadRequest() } }
        check(countMoved(lesson) == 0L && status(lesson) == "scheduled")

        val past = setup(1, "03:00", teacherLogin = null)
        val pastLesson = lessonOf(past.slot, pastMonday)
        move(OWNER, pastLesson, futureTuesday, "03:00", past.room).andExpect { status { isUnprocessableEntity() } }

        send("put", OWNER, "/lessons/$lesson/status", """{"cancelled":true}""").andExpect { status { isOk() } }
        move(OWNER, lesson, futureTuesday, "04:00", s.room).andExpect { status { isUnprocessableEntity() } }
    }

    @Test
    fun `a lesson with a recorded attendance or a makeup cannot be moved`() {
        val s = setup(1, "02:00", teacherLogin = null)
        val lesson = lessonOf(s.slot, futureMonday)
        jdbc.sql("update lessons set report = 'Já registrada' where id = :l").param("l", lesson).update()
        move(OWNER, lesson, futureTuesday, "02:00", s.room).andExpect { status { isUnprocessableEntity() } }

        val makeupOf = setup(1, "01:00", teacherLogin = null)
        val missed = lessonOf(makeupOf.slot, pastMonday)
        send("put", OWNER, "/lessons/$missed/record", record(missed, makeupOf.student, "absent_makeup")).andExpect { status { isOk() } }
        val created = send(
            "post", OWNER, "/lessons/$missed/makeup",
            """{"studentId":${makeupOf.student},"date":"$futureTuesday","startTime":"01:00","roomId":${makeupOf.room}}""",
        ).andExpect { status { isCreated() } }.andReturn().response.contentAsString
        val makeup = JsonPath.read<Number>(created, "$.id").toLong()
        move(OWNER, makeup, futureTuesday.plusDays(1), "01:00", makeupOf.room).andExpect { status { isUnprocessableEntity() } }
    }

    @Test
    fun `the owner marks and unmarks a holiday and a teacher cannot`() {
        val day = today.plusDays(200)
        send("put", TEACHER, "/holidays/$day", """{"name":"Natal"}""").andExpect { status { isForbidden() } }
        send("put", OWNER, "/holidays/$day", """{"name":"Natal"}""").andExpect { status { isNoContent() } }
        send("put", OWNER, "/holidays/$day", """{"name":"  "}""").andExpect { status { isNoContent() } }
        check(jdbc.sql("select count(*) from holidays where date = :d and name is null").param("d", day).query(Long::class.java).single() == 1L)
        val listed = get(OWNER, day).andReturn().response.contentAsString
        check(JsonPath.read<List<String>>(listed, "$.holidays[*].date") == listOf(day.toString()))
        send("delete", TEACHER, "/holidays/$day").andExpect { status { isForbidden() } }
        send("delete", OWNER, "/holidays/$day").andExpect { status { isNoContent() } }
        send("delete", OWNER, "/holidays/$day").andExpect { status { isNotFound() } }
    }

    private fun allow(vararg keys: String) {
        keys.forEach { send("put", OWNER, "/permissions/teachers/$it", """{"enabled":true}""").andExpect { status { isOk() } } }
    }

    @Test
    fun `a teacher sees, cancels and moves lessons of others only when the admin allows it`() {
        try {
            val mine = setup(1, "07:00")
            val theirs = setup(1, "07:30", teacherLogin = OTHER_TEACHER)
            val own = lessonOf(mine.slot, futureMonday)
            val other = lessonOf(theirs.slot, futureMonday)
            jdbc.sql("update lessons set report = 'Conteúdo do colega' where id = :l").param("l", other).update()
            move(TEACHER, other, futureMonday.plusDays(3), "07:30", theirs.room).andExpect { status { isNotFound() } }
            allow("lessons_move_others")
            move(TEACHER, other, futureMonday.plusDays(3), "07:30", theirs.room).andExpect { status { isNotFound() } }
            jdbc.sql("delete from teacher_permissions where permission = 'lessons_move_others'").update()
            send("put", TEACHER, "/lessons/$own/status", """{"cancelled":true}""").andExpect { status { isForbidden() } }
            allow("lessons_cancel")
            send("put", TEACHER, "/lessons/$other/status", """{"cancelled":true}""").andExpect { status { isNotFound() } }
            allow("agenda_view_others")
            val body = get(TEACHER, futureMonday).andExpect { status { isOk() } }.andReturn().response.contentAsString
            check(JsonPath.read<List<Number>>(body, "$.lessons[?(@.id == $other)].id").size == 1) { "the lesson of the other teacher is not listed" }
            check(JsonPath.read<List<String>>(body, "$.lessons[?(@.id == $other)].teacherName").single().isNotBlank()) { "the other teacher has no name" }
            check(JsonPath.read<List<Any?>>(body, "$.lessons[?(@.id == $other)].report").all { it == null }) { "the report of the other teacher leaked" }
            jdbc.sql("update lessons set report = null where id = :l").param("l", other).update()
            send("put", TEACHER, "/lessons/$other/status", """{"cancelled":true}""").andExpect { status { isForbidden() } }
            send("put", TEACHER, "/lessons/$other/record", record(other, theirs.student, "present")).andExpect { status { isForbidden() } }
            send("post", TEACHER, "/lessons/$other/makeup", """{"studentId":${theirs.student},"date":"$futureMonday","startTime":"09:00","roomId":${theirs.room}}""").andExpect { status { isForbidden() } }
            check(status(other) == "scheduled")
            send("put", TEACHER, "/lessons/$own/status", """{"cancelled":true}""").andExpect { status { isOk() } }
            check(status(own) == "cancelled")
            move(TEACHER, other, futureMonday.plusDays(3), "07:30", theirs.room).andExpect { status { isForbidden() } }
            allow("lessons_move_others")
            move(TEACHER, other, futureMonday.plusDays(3), "07:30", theirs.room).andExpect { status { isOk() } }
            check(status(other) == "cancelled")
        } finally {
            jdbc.sql("delete from teacher_permissions").update()
        }
    }
}
