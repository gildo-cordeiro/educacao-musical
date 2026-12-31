package br.com.escolamusica.api.notifications

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.ScheduleTestData
import org.junit.jupiter.api.AfterEach
import org.junit.jupiter.api.Test
import org.springframework.test.web.servlet.post
import java.time.LocalDate
import java.util.UUID
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class DailySummaryControllerTest : ApiTestBase() {

    private val today = LocalDate.now(java.time.ZoneId.of("America/Sao_Paulo"))
    private val push = WebPushReceiver()

    @AfterEach
    fun stopReceiver() = push.stop()

    private class TestSchool(val id: Long, val owner: UUID)

    private fun run(jobToken: String? = JOBS_TOKEN) = mockMvc.post("/jobs/daily-summary") {
        if (jobToken != null) header("X-Job-Token", jobToken)
    }

    private fun school(name: String): TestSchool {
        val id = jdbc.sql("insert into schools (name) values (:name) returning id").param("name", name).query(Long::class.java).single()
        val owner = UUID.randomUUID()
        jdbc.sql("insert into auth.users (id, email) values (:id, :email)").param("id", owner).param("email", "$owner@example.com").update()
        jdbc.sql("insert into user_roles (school_id, user_id, role) values (:school, :user, 'owner')").param("school", id).param("user", owner).update()
        return TestSchool(id, owner)
    }

    private fun subscribe(owner: UUID, path: String): Long =
        jdbc.sql("insert into push_subscriptions (user_id, endpoint, p256dh, auth) values (:u, :e, :p, :a) returning id")
            .param("u", owner).param("e", push.endpoint(path)).param("p", push.p256dh).param("a", push.auth)
            .query(Long::class.java).single()

    private fun invoice(school: TestSchool, student: String, fee: Int, dueDate: LocalDate, paid: Boolean = false): Long {
        val instrument = jdbc.sql("insert into instruments (name, school_id) values (:n, :s) returning id")
            .param("n", "Violão $student").param("s", school.id).query(Long::class.java).single()
        val plan = jdbc.sql("insert into plans (name, classes_per_week, drums_price, standard_price, school_id) values (:n, 1, 1, 1, :s) returning id")
            .param("n", "Plano $student").param("s", school.id).query(Long::class.java).single()
        val teacher = jdbc.sql("insert into teachers (name, payout_percentage, school_id) values (:n, 50, :s) returning id")
            .param("n", "Prof $student").param("s", school.id).query(Long::class.java).single()
        val studentId = jdbc.sql("insert into students (name, school_id) values (:n, :s) returning id")
            .param("n", student).param("s", school.id).query(Long::class.java).single()
        val enrollment = jdbc.sql(
            """
            insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, start_date, due_day, school_id)
            values (:st, :i, :t, :p, :fee, :start, 5, :s) returning id
            """,
        )
            .param("st", studentId).param("i", instrument).param("t", teacher).param("p", plan).param("fee", fee)
            .param("start", today.minusMonths(1)).param("s", school.id).query(Long::class.java).single()
        jdbc.sql("delete from invoices where enrollment_id = :e").param("e", enrollment).update()
        return jdbc.sql(
            """
            insert into invoices (enrollment_id, reference_month, due_date, amount, status, paid_on, payment_method)
            values (:e, :month, :due, :fee, cast(:status as invoice_status), :paidOn, cast(:method as payment_method)) returning id
            """,
        )
            .param("e", enrollment).param("month", today.withDayOfMonth(1)).param("due", dueDate).param("fee", fee)
            .param("status", if (paid) "paid" else "open").param("paidOn", if (paid) today else null).param("method", if (paid) "pix" else null)
            .query(Long::class.java).single()
    }

    private fun requestsAt(prefix: String) = push.requests.filter { it.path.startsWith(prefix) }

    @Test
    fun `sends each school's owner what is due, overdue and to pay, with that school's numbers only`() {
        val a = school("Resumo A")
        val b = school("Resumo B")
        subscribe(a.owner, "/ok/a")
        subscribe(b.owner, "/ok/b")
        invoice(a, "Aluno A1", 300, today)
        invoice(a, "Aluno A2", 1234, today)
        invoice(a, "Aluno A3", 150, today.minusDays(1))
        invoice(a, "Aluno A4", 200, today, paid = true)
        invoice(b, "Aluno B1", 90, today.minusDays(3))

        run().andExpect {
            status { isOk() }
            jsonPath("$.sent") { value(2) }
            jsonPath("$.removed") { value(0) }
        }

        val messageA = push.text(requestsAt("/ok/a").single())
        assertEquals(
            "{\"title\":\"Resumo do dia\",\"body\":\"Vencem hoje: 2 mensalidades (R$ 1.534,00)\\nAtrasadas: 1 (R$ 150,00)\\nRepasses a pagar: 1 (R$ 100,00)\"}",
            messageA,
        )
        assertEquals("{\"title\":\"Resumo do dia\",\"body\":\"Atrasadas: 1 (R$ 90,00)\"}", push.text(requestsAt("/ok/b").single()))
    }

    @Test
    fun `the push is signed with the VAPID key and encrypted for the browser`() {
        val school = school("Resumo Cabeçalhos")
        subscribe(school.owner, "/ok/headers")
        invoice(school, "Aluno H", 100, today)
        run().andExpect { status { isOk() } }
        val request = requestsAt("/ok/headers").single()
        val authorization = requireNotNull(request.authorization)
        assertTrue(authorization.startsWith("vapid t="))
        assertTrue(authorization.contains(", k="))
        assertEquals("aes128gcm", request.encoding)
    }

    @Test
    fun `a phone that no longer accepts notifications is forgotten`() {
        val school = school("Resumo Removido")
        val gone = subscribe(school.owner, "/gone/1")
        val kept = subscribe(school.owner, "/ok/removed")
        val failing = subscribe(school.owner, "/broken/1")
        invoice(school, "Aluno R", 100, today.minusDays(2))
        run().andExpect {
            jsonPath("$.sent") { value(1) }
            jsonPath("$.removed") { value(1) }
        }
        val left = jdbc.sql("select id from push_subscriptions where user_id = :u").param("u", school.owner).query(Long::class.java).list().toSet()
        assertEquals(setOf(kept, failing), left)
        assertTrue(gone !in left)
    }

    @Test
    fun `it goes out once a day per school`() {
        val school = school("Resumo Uma Vez")
        subscribe(school.owner, "/ok/once")
        invoice(school, "Aluno U", 100, today)
        run().andExpect { jsonPath("$.sent") { value(1) } }
        run().andExpect { jsonPath("$.sent") { value(0) } }
        assertEquals(1, requestsAt("/ok/once").size)
    }

    @Test
    fun `a school with nothing to say sends nothing and keeps the day free`() {
        val school = school("Resumo Vazio")
        subscribe(school.owner, "/ok/empty")
        run().andExpect { jsonPath("$.sent") { value(0) } }
        assertEquals(0, jdbc.sql("select count(*) from daily_summary_runs where school_id = :s").param("s", school.id).query(Int::class.java).single())
        invoice(school, "Aluno V", 100, today)
        run().andExpect { jsonPath("$.sent") { value(1) } }
    }

    @Test
    fun `a school whose owner has no subscription is not touched`() {
        val school = school("Resumo Sem Telefone")
        invoice(school, "Aluno S", 100, today)
        run()
        assertEquals(0, jdbc.sql("select count(*) from daily_summary_runs where school_id = :s").param("s", school.id).query(Int::class.java).single())
    }

    @Test
    fun `the month's invoices are generated for every school first`() {
        val school = school("Resumo Gera")
        subscribe(school.owner, "/ok/generate")
        val seed = invoice(school, "Aluno G", 100, today.plusDays(10))
        val enrollment = jdbc.sql("select enrollment_id from invoices where id = :i").param("i", seed).query(Long::class.java).single()
        jdbc.sql("delete from invoices where id = :i").param("i", seed).update()
        run()
        assertEquals(
            1,
            jdbc.sql("select count(*) from invoices where enrollment_id = :e and reference_month = :m")
                .param("e", enrollment).param("m", today.withDayOfMonth(1)).query(Int::class.java).single(),
        )
    }

    private fun createTeacher(school: TestSchool, schoolName: String): Pair<UUID, Long> {
        val user = UUID.randomUUID()
        jdbc.sql("insert into auth.users (id, email) values (:id, :email)").param("id", user).param("email", "$user@example.com").update()
        jdbc.sql("insert into user_roles (school_id, user_id, role) values (:school, :user, 'teacher')").param("school", school.id).param("user", user).update()
        return user to ScheduleTestData.teacherOf(jdbc, user, schoolName)
    }

    private fun lessonToday(schoolName: String, teacher: Long) {
        val room = ScheduleTestData.room(jdbc, "Sala 9", schoolName)
        val slot = ScheduleTestData.slot(jdbc, teacher, room, today.dayOfWeek.value % 7, "16:00")
        val plan = ScheduleTestData.plan(jdbc, ScheduleTestData.unique("Plano"), 1, schoolName)
        val enrollment = ScheduleTestData.enroll(jdbc, ScheduleTestData.student(jdbc, ScheduleTestData.unique("Aluno"), schoolName), teacher, plan, slot, school = schoolName)
        jdbc.sql("update enrollments set start_date = current_date - 60, created_at = now() - interval '60 days' where id = :e").param("e", enrollment).update()
        jdbc.sql("delete from invoices where enrollment_id = :e").param("e", enrollment).update()
    }

    @Test
    fun `each teacher gets only their own lessons and the owner gets the count`() {
        val name = "Resumo Aulas"
        val school = school(name)
        val (teacherUser, teacher) = createTeacher(school, name)
        val (idleUser, _) = createTeacher(school, name)
        subscribe(school.owner, "/ok/owner-lessons")
        subscribe(teacherUser, "/ok/teacher-lessons")
        subscribe(idleUser, "/ok/teacher-idle")
        lessonToday(name, teacher)
        run().andExpect { jsonPath("$.sent") { value(2) } }
        val ownerMessage = push.text(requestsAt("/ok/owner-lessons").single())
        check(ownerMessage.startsWith("{\"title\":\"Resumo do dia\"") && ownerMessage.contains("Aulas hoje: 1")) { "owner message: $ownerMessage" }
        val teacherMessage = push.text(requestsAt("/ok/teacher-lessons").single())
        check(teacherMessage == "{\"title\":\"Suas aulas de hoje\",\"body\":\"Aulas hoje: 1, a primeira às 16:00 (Sala 9)\"}") { "teacher message: $teacherMessage" }
        check(requestsAt("/ok/teacher-idle").isEmpty()) { "idle teacher got a message" }
    }

    @Test
    fun `a trial class of today reaches the owner without the name and its teacher with it, in the school's time zone`() {
        val name = "Resumo Experimental"
        val school = school(name)
        val (teacherUser, teacher) = createTeacher(school, name)
        val (idleUser, _) = createTeacher(school, name)
        subscribe(school.owner, "/ok/owner-trial")
        subscribe(teacherUser, "/ok/teacher-trial")
        subscribe(idleUser, "/ok/idle-trial")
        jdbc.sql("insert into leads (name, teacher_id, trial_class_at, school_id) values (:n, :t, cast(:at as timestamptz), :s)")
            .param("n", "Paulo Teste").param("t", teacher).param("at", "${today}T22:30:00-03:00").param("s", school.id).update()
        run().andExpect { jsonPath("$.sent") { value(2) } }
        assertEquals("{\"title\":\"Resumo do dia\",\"body\":\"Aula experimental às 22:30\"}", push.text(requestsAt("/ok/owner-trial").single()))
        assertEquals(
            "{\"title\":\"Suas aulas de hoje\",\"body\":\"Aula experimental: Paulo Teste às 22:30\"}",
            push.text(requestsAt("/ok/teacher-trial").single()),
        )
        assertEquals(0, requestsAt("/ok/idle-trial").size)
    }

    @Test
    fun `the token is required and checked`() {
        run(jobToken = null).andExpect { status { isForbidden() } }
        run(jobToken = "outro").andExpect { status { isForbidden() } }
    }
}
