package br.com.escolamusica.api.enrollments

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.ScheduleTestData
import br.com.escolamusica.api.ScheduleTestData.unique
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.post
import org.springframework.test.web.servlet.put
import java.util.UUID

class EnrollmentControllerTest : ApiTestBase() {

    private inner class World {
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val otherRoom = ScheduleTestData.room(jdbc, unique("Sala"))
        val student = ScheduleTestData.student(jdbc, unique("Aluno"))
        val instrument = ScheduleTestData.instrument(jdbc)
        val one = ScheduleTestData.plan(jdbc, unique("Plano"), 1)
        val two = ScheduleTestData.plan(jdbc, unique("Plano"), 2)
    }

    private fun world() = World()

    private fun json(w: World, plan: Long, slots: List<Long>, student: Long = w.student, status: String = "active", fee: String = "150.00", teacher: Long = w.teacher) =
        """{"studentId":$student,"instrumentId":${w.instrument},"teacherId":$teacher,"planId":$plan,"monthlyFee":$fee,
            "startDate":"2041-03-01","dueDay":10,"status":"$status","slotIds":${slots}}"""

    private fun create(user: UUID, body: String): ResultActionsDsl = mockMvc.post("/enrollments") {
        header("Authorization", "Bearer ${token(sub = user)}")
        contentType = MediaType.APPLICATION_JSON
        content = body
    }

    private fun update(user: UUID, id: Long, body: String): ResultActionsDsl = mockMvc.put("/enrollments/$id") {
        header("Authorization", "Bearer ${token(sub = user)}")
        contentType = MediaType.APPLICATION_JSON
        content = body
    }

    private fun count(sql: String, vararg params: Pair<String, Any>): Long =
        jdbc.sql(sql).params(params.toMap()).query(Long::class.java).single()

    @Test
    fun `the owner creates an enrollment with its slots and the first invoice`() {
        val w = world()
        val monday = ScheduleTestData.slot(jdbc, w.teacher, w.room, 1, "14:00")
        val wednesday = ScheduleTestData.slot(jdbc, w.teacher, w.room, 3, "14:00")
        create(OWNER, json(w, w.two, listOf(wednesday, monday))).andExpect {
            status { isCreated() }
            jsonPath("$.id") { isNumber() }
        }
        val id = jdbc.sql("select id from enrollments where student_id = :s").param("s", w.student).query(Long::class.java).single()
        check(count("select count(*) from enrollment_slots where enrollment_id = :e", "e" to id) == 2L)
        check(count("select count(*) from invoices where enrollment_id = :e", "e" to id) == 1L)
    }

    @Test
    fun `an active enrollment needs exactly the slots its plan has per week`() {
        val w = world()
        val monday = ScheduleTestData.slot(jdbc, w.teacher, w.room, 1, "14:00")
        create(OWNER, json(w, w.two, listOf(monday))).andExpect {
            status { isUnprocessableEntity() }
            jsonPath("$.message") { value("O plano tem 2 aula(s) por semana: escolha 2 horário(s).") }
        }
        create(OWNER, json(w, w.one, listOf(monday, monday))).andExpect { status { isCreated() } }
        check(count("select count(*) from enrollment_slots es join enrollments e on e.id = es.enrollment_id where e.student_id = :s", "s" to w.student) == 1L)
    }

    @Test
    fun `an ended enrollment is saved without slots`() {
        val w = world()
        create(OWNER, json(w, w.two, emptyList(), status = "ended")).andExpect { status { isCreated() } }
    }

    @Test
    fun `a slot of another teacher, an inactive one and a full one are refused`() {
        val w = world()
        val other = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val others = ScheduleTestData.slot(jdbc, other, w.room, 1, "14:00")
        val inactive = ScheduleTestData.slot(jdbc, w.teacher, w.otherRoom, 2, "14:00", active = false)
        val full = ScheduleTestData.slot(jdbc, w.teacher, w.otherRoom, 3, "14:00")
        ScheduleTestData.enroll(jdbc, ScheduleTestData.student(jdbc, unique("Aluno")), w.teacher, w.one, full)
        create(OWNER, json(w, w.one, listOf(others))).andExpect {
            status { isUnprocessableEntity() }
            jsonPath("$.message") { value("O horário de segunda às 14:00 é de outro professor.") }
        }
        create(OWNER, json(w, w.one, listOf(inactive))).andExpect {
            status { isUnprocessableEntity() }
            jsonPath("$.message") { value("O horário de terça às 14:00 está desativado.") }
        }
        create(OWNER, json(w, w.one, listOf(full))).andExpect {
            status { isUnprocessableEntity() }
            jsonPath("$.message") { value("O horário de quarta às 14:00 já está cheio.") }
        }
    }

    @Test
    fun `a group slot fills up and an ended enrollment frees its spot`() {
        val w = world()
        val group = ScheduleTestData.slot(jdbc, w.teacher, w.room, 2, "18:00", kind = "group", capacity = 2)
        val first = ScheduleTestData.enroll(jdbc, ScheduleTestData.student(jdbc, unique("Aluno")), w.teacher, w.one, group)
        ScheduleTestData.enroll(jdbc, ScheduleTestData.student(jdbc, unique("Aluno")), w.teacher, w.one, group)
        create(OWNER, json(w, w.one, listOf(group))).andExpect { status { isUnprocessableEntity() } }
        update(OWNER, first, json(w, w.one, listOf(group), student = jdbc.sql("select student_id from enrollments where id = :e").param("e", first).query(Long::class.java).single(), status = "ended"))
            .andExpect { status { isOk() } }
        create(OWNER, json(w, w.one, listOf(group))).andExpect { status { isCreated() } }
    }

    @Test
    fun `a student cannot have two overlapping classes`() {
        val w = world()
        val other = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val first = ScheduleTestData.slot(jdbc, w.teacher, w.room, 1, "14:00")
        val overlapping = ScheduleTestData.slot(jdbc, other, w.otherRoom, 1, "14:30")
        val third = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val back = ScheduleTestData.slot(jdbc, third, ScheduleTestData.room(jdbc, unique("Sala")), 1, "15:00")
        create(OWNER, json(w, w.one, listOf(first))).andExpect { status { isCreated() } }
        create(OWNER, json(w, w.one, listOf(overlapping), teacher = other)).andExpect {
            status { isUnprocessableEntity() }
            jsonPath("$.message") { value("O aluno já tem outra aula nesse horário (segunda às 14:30).") }
        }
        create(OWNER, json(w, w.one, listOf(back), teacher = third)).andExpect { status { isCreated() } }
    }

    @Test
    fun `editing keeps the enrollment's own spots and replaces its slots`() {
        val w = world()
        val monday = ScheduleTestData.slot(jdbc, w.teacher, w.room, 1, "14:00")
        val friday = ScheduleTestData.slot(jdbc, w.teacher, w.room, 5, "14:00")
        val enrollment = ScheduleTestData.enroll(jdbc, w.student, w.teacher, w.one, monday)
        update(OWNER, enrollment, json(w, w.one, listOf(monday), fee = "180.00")).andExpect {
            status { isOk() }
            jsonPath("$.id") { value(enrollment) }
        }
        update(OWNER, enrollment, json(w, w.one, listOf(friday))).andExpect { status { isOk() } }
        check(count("select count(*) from enrollment_slots where enrollment_id = :e and slot_id = :s", "e" to enrollment, "s" to friday) == 1L)
        check(count("select count(*) from enrollment_slots where enrollment_id = :e", "e" to enrollment) == 1L)
        check(count("select count(*) from enrollments where id = :e and monthly_fee = 150", "e" to enrollment) == 1L)
    }

    @Test
    fun `references from another school or a missing enrollment are not found`() {
        val w = world()
        val foreignStudent = ScheduleTestData.student(jdbc, unique("Aluno"), ScheduleTestData.SCHOOL_B)
        create(OWNER, json(w, w.one, emptyList(), student = foreignStudent, status = "ended")).andExpect {
            status { isNotFound() }
            jsonPath("$.message") { value("Aluno não encontrado.") }
        }
        update(OWNER, 987654321, json(w, w.one, emptyList(), status = "ended")).andExpect {
            status { isNotFound() }
            jsonPath("$.message") { value("Matrícula não encontrada.") }
        }
        val enrollment = ScheduleTestData.enroll(jdbc, w.student, w.teacher, w.one)
        update(OWNER_B, enrollment, json(w, w.one, emptyList(), status = "ended")).andExpect { status { isNotFound() } }
    }

    @Test
    fun `a teacher cannot save enrollments and a bad fee gets a message`() {
        val w = world()
        create(TEACHER, json(w, w.one, emptyList(), status = "ended")).andExpect { status { isForbidden() } }
        update(TEACHER, 1, json(w, w.one, emptyList(), status = "ended")).andExpect { status { isForbidden() } }
        create(OWNER, json(w, w.one, emptyList(), status = "ended", fee = "0")).andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("A mensalidade precisa ser maior que zero.") }
        }
    }
}
