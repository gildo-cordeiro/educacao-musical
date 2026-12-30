package br.com.escolamusica.api.slots

import br.com.escolamusica.api.shared.time.TimeConfig
import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.ScheduleTestData
import br.com.escolamusica.api.ScheduleTestData.unique
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.delete
import org.springframework.test.web.servlet.post
import org.springframework.test.web.servlet.put
import java.time.LocalDate
import java.time.ZoneId
import java.util.UUID

class SlotControllerTest : ApiTestBase() {

    private fun body(teacher: Long, room: Long, weekday: Int = 1, start: String = "14:00", kind: String = "individual", capacity: Int = 1, active: Boolean = true) =
        """{"teacherId":$teacher,"roomId":$room,"weekday":$weekday,"startTime":"$start","kind":"$kind","capacity":$capacity,"active":$active}"""

    private fun create(user: UUID, json: String): ResultActionsDsl = mockMvc.post("/slots") {
        header("Authorization", "Bearer ${token(sub = user)}")
        contentType = MediaType.APPLICATION_JSON
        content = json
    }

    private fun update(user: UUID, id: Long, json: String): ResultActionsDsl = mockMvc.put("/slots/$id") {
        header("Authorization", "Bearer ${token(sub = user)}")
        contentType = MediaType.APPLICATION_JSON
        content = json
    }

    private fun delete(user: UUID, id: Long): ResultActionsDsl = mockMvc.delete("/slots/$id") {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    private fun count(sql: String, vararg params: Pair<String, Any>): Long =
        jdbc.sql(sql).params(params.toMap()).query(Long::class.java).single()

    private fun lessonOn(slot: Long, date: LocalDate) =
        jdbc.sql("insert into lessons (slot_id, date, teacher_id, room_id, start_time, duration_min) select id, :date, teacher_id, room_id, start_time, duration_min from slots where id = :slot returning id")
            .param("date", date).param("slot", slot).query(Long::class.java).single()

    @Test
    fun `the owner creates a slot with the default duration`() {
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        create(OWNER, body(teacher, room, weekday = 2, start = "10:00")).andExpect {
            status { isCreated() }
            jsonPath("$.id") { isNumber() }
        }
        check(count("select count(*) from slots where teacher_id = :t and duration_min = 60 and weekday = 2", "t" to teacher) == 1L)
    }

    @Test
    fun `a teacher and a login of another school cannot save a slot`() {
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        create(TEACHER, body(teacher, room)).andExpect { status { isForbidden() } }
        val slot = ScheduleTestData.slot(jdbc, teacher, room, 3, "09:00")
        update(TEACHER, slot, body(teacher, room, weekday = 4)).andExpect { status { isForbidden() } }
        delete(TEACHER, slot).andExpect { status { isForbidden() } }
        update(OWNER_B, slot, body(teacher, room)).andExpect { status { isNotFound() } }
        delete(OWNER_B, slot).andExpect { status { isNotFound() } }
        create(OWNER_B, body(teacher, room)).andExpect { status { isNotFound() } }
        check(count("select count(*) from slots where id = :s and weekday = 3", "s" to slot) == 1L)
    }

    @Test
    fun `a room or teacher already busy at that time is refused with its own message`() {
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val otherTeacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val otherRoom = ScheduleTestData.room(jdbc, unique("Sala"))
        ScheduleTestData.slot(jdbc, teacher, room, 1, "14:00")
        create(OWNER, body(otherTeacher, room, start = "14:30")).andExpect {
            status { isConflict() }
            jsonPath("$.message") { value("Essa sala já está ocupada nesse dia e horário.") }
        }
        create(OWNER, body(teacher, otherRoom, start = "13:30")).andExpect {
            status { isConflict() }
            jsonPath("$.message") { value("Esse professor já tem outro horário nesse dia e hora.") }
        }
    }

    @Test
    fun `capacity must match the kind`() {
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        create(OWNER, body(teacher, room, kind = "individual", capacity = 3)).andExpect {
            status { isUnprocessableEntity() }
            jsonPath("$.message") { value("Horário individual tem 1 vaga.") }
        }
        create(OWNER, body(teacher, room, kind = "group", capacity = 1)).andExpect {
            status { isUnprocessableEntity() }
            jsonPath("$.message") { value("Horário em grupo tem pelo menos 2 vagas.") }
        }
    }

    @Test
    fun `incomplete data gets a Portuguese message`() {
        create(OWNER, """{"teacherId":1,"roomId":1,"weekday":9,"startTime":"14:00","kind":"individual","capacity":1}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Escolha o dia da semana.") }
        }
        create(OWNER, """{"teacherId":1,"roomId":1,"weekday":1,"startTime":"","kind":"individual","capacity":1}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Informe o horário de início.") }
        }
    }

    @Test
    fun `a slot with students keeps its teacher, stays active and keeps enough spots`() {
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val otherTeacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val plan = ScheduleTestData.plan(jdbc, unique("Plano"), 1)
        val slot = ScheduleTestData.slot(jdbc, teacher, room, 2, "18:00", kind = "group", capacity = 2)
        ScheduleTestData.enroll(jdbc, ScheduleTestData.student(jdbc, unique("Aluno")), teacher, plan, slot)
        ScheduleTestData.enroll(jdbc, ScheduleTestData.student(jdbc, unique("Aluno")), teacher, plan, slot)

        update(OWNER, slot, body(otherTeacher, room, 2, "18:00", "group", 2)).andExpect {
            status { isUnprocessableEntity() }
            jsonPath("$.message") { value("Este horário tem alunos matriculados: não dá para trocar o professor.") }
        }
        update(OWNER, slot, body(teacher, room, 2, "18:00", "group", 2, active = false)).andExpect {
            status { isUnprocessableEntity() }
            jsonPath("$.message") { value("Este horário tem alunos matriculados: tire-os nas matrículas antes de desativar.") }
        }
        update(OWNER, slot, body(teacher, room, 2, "18:00", "individual", 1)).andExpect {
            status { isUnprocessableEntity() }
            jsonPath("$.message") { value("Este horário já tem 2 alunos: as vagas não podem ser menos que isso.") }
        }
        delete(OWNER, slot).andExpect {
            status { isUnprocessableEntity() }
            jsonPath("$.message") { value("Este horário tem alunos matriculados: tire-os nas matrículas antes.") }
        }
        update(OWNER, slot, body(teacher, room, 2, "19:00", "group", 3)).andExpect { status { isOk() } }
    }

    @Test
    fun `an ended enrollment does not hold a slot`() {
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val plan = ScheduleTestData.plan(jdbc, unique("Plano"), 1)
        val slot = ScheduleTestData.slot(jdbc, teacher, room, 4, "08:00")
        ScheduleTestData.enroll(jdbc, ScheduleTestData.student(jdbc, unique("Aluno")), teacher, plan, slot, status = "ended")
        delete(OWNER, slot).andExpect { status { isNoContent() } }
        check(count("select count(*) from slots where id = :s", "s" to slot) == 0L)
    }

    @Test
    fun `moving a slot drops its untouched upcoming lessons and keeps the past and the touched ones`() {
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val slot = ScheduleTestData.slot(jdbc, teacher, room, 1, "14:00")
        val today = LocalDate.now(ZoneId.of(TimeConfig.SCHOOL_ZONE))
        val past = lessonOn(slot, today.minusDays(14))
        val upcoming = lessonOn(slot, today.plusDays(7))
        val cancelled = lessonOn(slot, today.plusDays(14))
        jdbc.sql("update lessons set status = 'cancelled' where id = :id").param("id", cancelled).update()
        update(OWNER, slot, body(teacher, room, 1, "15:00")).andExpect { status { isOk() } }
        check(count("select count(*) from lessons where id = :id", "id" to past) == 1L)
        check(count("select count(*) from lessons where id = :id", "id" to upcoming) == 0L)
        check(count("select count(*) from lessons where id = :id", "id" to cancelled) == 1L)
    }

    @Test
    fun `deleting a slot clears its untouched lessons but a slot with history stays`() {
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val clean = ScheduleTestData.slot(jdbc, teacher, room, 5, "10:00")
        lessonOn(clean, LocalDate.now(ZoneId.of(TimeConfig.SCHOOL_ZONE)).minusDays(3))
        delete(OWNER, clean).andExpect { status { isNoContent() } }
        check(count("select count(*) from slots where id = :s", "s" to clean) == 0L)

        val held = ScheduleTestData.slot(jdbc, teacher, room, 5, "12:00")
        val lesson = lessonOn(held, LocalDate.now(ZoneId.of(TimeConfig.SCHOOL_ZONE)).minusDays(3))
        jdbc.sql("update lessons set report = 'Escalas' where id = :id").param("id", lesson).update()
        delete(OWNER, held).andExpect { status { isConflict() } }
        check(count("select count(*) from slots where id = :s", "s" to held) == 1L)
    }
}
