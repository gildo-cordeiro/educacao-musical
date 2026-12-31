package br.com.escolamusica.api.permissions

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.ScheduleTestData
import com.jayway.jsonpath.JsonPath
import org.junit.jupiter.api.AfterEach
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.delete
import org.springframework.test.web.servlet.get
import org.springframework.test.web.servlet.post
import org.springframework.test.web.servlet.put
import java.util.UUID

class PermissionEnforcementTest : ApiTestBase() {

    @AfterEach
    fun clean() {
        jdbc.sql("delete from teacher_permissions").update()
    }

    private fun turnOn(key: String) {
        mockMvc.put("/permissions/teachers/$key") {
            header("Authorization", "Bearer ${token(sub = OWNER)}")
            contentType = MediaType.APPLICATION_JSON
            content = """{"enabled":true}"""
        }.andExpect { status { isOk() } }
    }

    private fun turnOff(key: String) {
        mockMvc.put("/permissions/teachers/$key") {
            header("Authorization", "Bearer ${token(sub = OWNER)}")
            contentType = MediaType.APPLICATION_JSON
            content = """{"enabled":false}"""
        }.andExpect { status { isOk() } }
    }

    private fun get(user: UUID, path: String): ResultActionsDsl = mockMvc.get(path) {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    private fun post(user: UUID, path: String, body: String): ResultActionsDsl = mockMvc.post(path) {
        header("Authorization", "Bearer ${token(sub = user)}")
        contentType = MediaType.APPLICATION_JSON
        content = body
    }

    private fun put(user: UUID, path: String, body: String): ResultActionsDsl = mockMvc.put(path) {
        header("Authorization", "Bearer ${token(sub = user)}")
        contentType = MediaType.APPLICATION_JSON
        content = body
    }

    private fun refused(result: ResultActionsDsl) = result.andExpect {
        status { isForbidden() }
        jsonPath("$.message") { value("O administrador não liberou isso para o seu perfil.") }
    }

    @Test
    fun `the teacher reads students, enrollments and trial classes while those permissions are on`() {
        get(TEACHER, "/students").andExpect { status { isOk() } }
        get(TEACHER, "/enrollments").andExpect { status { isOk() } }
        get(TEACHER, "/leads").andExpect { status { isOk() } }
    }

    @Test
    fun `turning students off closes the teacher's student list, and not the owner's`() {
        turnOff("students_view_own")
        refused(get(TEACHER, "/students"))
        refused(get(TEACHER, "/students/1"))
        refused(get(TEACHER, "/students/1/lessons"))
        get(OWNER, "/students").andExpect { status { isOk() } }
    }

    @Test
    fun `turning enrollments off closes the teacher's enrollments, and not the owner's`() {
        turnOff("enrollments_view_own")
        refused(get(TEACHER, "/enrollments"))
        get(OWNER, "/enrollments").andExpect { status { isOk() } }
    }

    @Test
    fun `turning the trial class result off closes the teacher's leads`() {
        turnOff("trial_result")
        refused(get(TEACHER, "/leads"))
        refused(put(TEACHER, "/leads/1/status", """{"status":"attended"}"""))
        get(OWNER, "/leads").andExpect { status { isOk() } }
    }

    @Test
    fun `a teacher manages students and sees the whole school only after the administrator allows it`() {
        val other = ScheduleTestData.student(jdbc, "Aluno De Outra Professora")
        get(TEACHER, "/students/$other").andExpect { status { isNotFound() } }
        refused(post(TEACHER, "/students", """{"name":"Aluno Novo"}"""))
        turnOn("students_manage")
        val created = post(TEACHER, "/students", """{"name":"Aluno Da Professora","guardian":{"name":"Mãe","cpf":"12345678909"}}""")
            .andExpect { status { isCreated() } }.andReturn().response.contentAsString
        val student = Regex("\"id\":(\\d+)").find(created)!!.groupValues[1].toLong()
        get(TEACHER, "/students/$other").andExpect { status { isOk() } }
        val stored = jdbc.sql("select count(*) from guardians g join students s on s.guardian_id = g.id where s.id = :s and g.cpf is not null").param("s", student).query(Long::class.java).single()
        check(stored == 0L) { "the CPF was stored although the teacher cannot see it" }
        turnOn("guardian_cpf_view")
        put(TEACHER, "/students/$student", """{"name":"Aluno Da Professora","guardian":{"name":"Mãe","cpf":"12345678909"}}""").andExpect { status { isOk() } }
        get(TEACHER, "/students/$student").andExpect { jsonPath("$.guardian.cpf") { value("12345678909") } }
        refused(mockMvc.delete("/students/$other") { header("Authorization", "Bearer ${token(sub = TEACHER)}") })
    }

    @Test
    fun `a teacher enrolls on their own slot at the plan price, without seeing the fee`() {
        val teacher = ScheduleTestData.teacherOf(jdbc, TEACHER)
        val room = ScheduleTestData.room(jdbc, ScheduleTestData.unique("Sala"))
        val slot = ScheduleTestData.slot(jdbc, teacher, room, 3, "11:00")
        val student = ScheduleTestData.student(jdbc, ScheduleTestData.unique("Aluno"))
        val instrument = ScheduleTestData.instrument(jdbc)
        val plan = ScheduleTestData.plan(jdbc, ScheduleTestData.unique("Plano"), 1)
        val body = """{"studentId":$student,"instrumentId":$instrument,"teacherId":$teacher,"planId":$plan,"monthlyFee":0,
            "startDate":"2041-03-01","dueDay":10,"status":"active","slotIds":[$slot]}"""
        refused(post(TEACHER, "/enrollments", body))
        turnOn("students_manage")
        turnOn("enrollments_manage")
        val created = post(TEACHER, "/enrollments", body).andExpect { status { isCreated() } }.andReturn().response.contentAsString
        val id = Regex("\"id\":(\\d+)").find(created)!!.groupValues[1].toLong()
        val fee = jdbc.sql("select monthly_fee from enrollments where id = :i").param("i", id).query(java.math.BigDecimal::class.java).single()
        check(fee.compareTo(java.math.BigDecimal(100)) == 0) { "the plan price was not used: $fee" }
        val listed = get(TEACHER, "/enrollments").andExpect { status { isOk() } }.andReturn().response.contentAsString
        check(JsonPath.read<List<Any?>>(listed, "$.enrollments[?(@.id == $id)]").size == 1) { "the teacher does not see the enrollment" }
        check(JsonPath.read<List<Any?>>(listed, "$.enrollments[?(@.id == $id)].monthlyFee").all { it == null }) { "the fee leaked" }
        turnOn("enrollment_fee_view")
        get(TEACHER, "/enrollments").andExpect { jsonPath("$.enrollments[?(@.id == $id)].monthlyFee") { value(100.0) } }
        val other = ScheduleTestData.teacher(jdbc, ScheduleTestData.unique("Outro"))
        post(TEACHER, "/enrollments", body.replace("\"teacherId\":$teacher", "\"teacherId\":$other")).andExpect {
            status { isForbidden() }
            jsonPath("$.message") { value("Você só pode matricular alunos nos seus próprios horários.") }
        }
        refused(mockMvc.delete("/enrollments/$id") { header("Authorization", "Bearer ${token(sub = TEACHER)}") })
    }

    @Test
    fun `the teacher's home still opens without the trial class permission`() {
        turnOff("trial_result")
        get(TEACHER, "/home").andExpect {
            status { isOk() }
            jsonPath("$.trials") { isEmpty() }
        }
    }

    @Test
    fun `turning the lesson permissions off refuses the teacher before any lesson is looked up`() {
        turnOff("attendance_record")
        turnOff("makeup_schedule")
        turnOff("lessons_move_own")
        refused(put(TEACHER, "/lessons/1/record", """{"report":null,"marks":[]}"""))
        refused(post(TEACHER, "/lessons/1/makeup", """{"studentId":1,"date":"2030-01-07","startTime":"10:00","roomId":1}"""))
        refused(
            mockMvc.delete("/lessons/1/makeup/1") { header("Authorization", "Bearer ${token(sub = TEACHER)}") },
        )
        refused(post(TEACHER, "/lessons/1/move", """{"date":"2030-01-07","startTime":"10:00","roomId":1}"""))
        refused(mockMvc.delete("/lessons/1/move") { header("Authorization", "Bearer ${token(sub = TEACHER)}") })
    }

    @Test
    fun `a teacher registers and converts only their own leads when the admin allows it`() {
        val mine = ScheduleTestData.teacherOf(jdbc, TEACHER)
        val other = ScheduleTestData.teacher(jdbc, ScheduleTestData.unique("Outro"))
        val trial = "\"trialClassAt\":\"2027-01-06T15:00:00-03:00\""
        val name = ScheduleTestData.unique("Interessada")
        refused(post(TEACHER, "/leads", """{"name":"$name",$trial}"""))
        turnOn("leads_manage")
        val created = post(TEACHER, "/leads", """{"name":"$name","teacherId":$other,"status":"dropped",$trial}""").andExpect { status { isCreated() } }.andReturn().response.contentAsString
        val id = JsonPath.read<Number>(created, "$.id").toLong()
        val row = jdbc.sql("select teacher_id, status::text as status from leads where id = :i").param("i", id).query { rs, _ -> rs.getLong("teacher_id") to rs.getString("status") }.single()
        check(row == mine to "scheduled") { "the lead was not made the teacher's own and scheduled: $row" }
        put(TEACHER, "/leads/$id", """{"name":"$name Souza","teacherId":$other,"status":"attended",$trial}""").andExpect { status { isOk() } }
        val edited = jdbc.sql("select name, status::text as status, teacher_id from leads where id = :i").param("i", id).query { rs, _ -> Triple(rs.getString("name"), rs.getString("status"), rs.getLong("teacher_id")) }.single()
        check(edited == Triple("$name Souza", "attended", mine)) { "unexpected lead after the edit: $edited" }
        turnOff("trial_result")
        get(TEACHER, "/leads").andExpect { status { isOk() } }
        put(TEACHER, "/leads/$id", """{"name":"$name Lima","status":"dropped",$trial}""").andExpect { status { isOk() } }
        val kept = jdbc.sql("select status::text from leads where id = :i").param("i", id).query(String::class.java).single()
        check(kept == "attended") { "the result changed without its switch: $kept" }
        val notMineBody = post(OWNER, "/leads", """{"name":"${ScheduleTestData.unique("Dele")}","teacherId":$other,$trial}""").andExpect { status { isCreated() } }.andReturn().response.contentAsString
        val notMine = JsonPath.read<Number>(notMineBody, "$.id").toLong()
        put(TEACHER, "/leads/$notMine", """{"name":"Invasão",$trial}""").andExpect { status { isNotFound() } }
        mockMvc.delete("/leads/$id") { header("Authorization", "Bearer ${token(sub = TEACHER)}") }.andExpect { status { isForbidden() } }
        val student = ScheduleTestData.student(jdbc, ScheduleTestData.unique("Aluno"))
        turnOn("students_manage")
        put(TEACHER, "/leads/$id/student", """{"studentId":$student}""").andExpect { status { isOk() } }
        put(TEACHER, "/leads/$id", """{"name":"Outra vez",$trial}""").andExpect { status { isUnprocessableEntity() } }
        put(TEACHER, "/leads/$id/status", """{"status":"attended"}""").andExpect { status { isForbidden() } }
        put(TEACHER, "/leads/$notMine/student", """{"studentId":$student}""").andExpect { status { isNotFound() } }
        val converted = jdbc.sql("select status::text from leads where id = :i").param("i", id).query(String::class.java).single()
        check(converted == "enrolled") { "the lead was not converted: $converted" }
    }

    @Test
    fun `a teacher manages only their own weekly slots when the admin allows it`() {
        val mine = ScheduleTestData.teacherOf(jdbc, TEACHER)
        val other = ScheduleTestData.teacher(jdbc, ScheduleTestData.unique("Outro"))
        val room = ScheduleTestData.room(jdbc, ScheduleTestData.unique("Sala"))
        val theirs = ScheduleTestData.slot(jdbc, other, room, 5, "09:00")
        fun body(teacher: Long, start: String) = """{"teacherId":$teacher,"roomId":$room,"weekday":2,"startTime":"$start","kind":"individual","capacity":1,"active":true}"""
        refused(post(TEACHER, "/slots", body(mine, "08:00")))
        turnOn("slots_manage")
        val created = post(TEACHER, "/slots", body(other, "08:00")).andExpect { status { isCreated() } }.andReturn().response.contentAsString
        val id = JsonPath.read<Number>(created, "$.id").toLong()
        val owner = jdbc.sql("select teacher_id from slots where id = :i").param("i", id).query(Long::class.java).single()
        check(owner == mine) { "the slot was not made the teacher's own: $owner" }
        put(TEACHER, "/slots/$id", body(other, "08:30")).andExpect { status { isOk() } }
        val start = jdbc.sql("select start_time::text from slots where id = :i").param("i", id).query(String::class.java).single()
        check(start.startsWith("08:30")) { "the slot was not edited: $start" }
        turnOn("agenda_view_others")
        put(TEACHER, "/slots/$theirs", body(mine, "10:00")).andExpect { status { isNotFound() } }
        mockMvc.delete("/slots/$theirs") { header("Authorization", "Bearer ${token(sub = TEACHER)}") }.andExpect { status { isNotFound() } }
        mockMvc.delete("/slots/$id") { header("Authorization", "Bearer ${token(sub = TEACHER)}") }.andExpect { status { isNoContent() } }
    }

    @Test
    fun `a teacher manages the catalog only when the admin allows it`() {
        val name = ScheduleTestData.unique("Sala")
        refused(post(TEACHER, "/rooms", """{"name":"$name"}"""))
        refused(post(TEACHER, "/instruments", """{"name":"${ScheduleTestData.unique("Instr")}","priceTier":"standard"}"""))
        refused(post(TEACHER, "/plans", """{"name":"${ScheduleTestData.unique("Plano")}","classesPerWeek":3,"drumsPrice":300,"standardPrice":250}"""))
        turnOn("catalog_manage")
        val created = post(TEACHER, "/rooms", """{"name":"$name"}""").andExpect { status { isCreated() } }.andReturn().response.contentAsString
        val room = JsonPath.read<Number>(created, "$.id").toLong()
        put(TEACHER, "/rooms/$room", """{"name":"$name 2"}""").andExpect { status { isOk() } }
        check(jdbc.sql("select name from rooms where id = :i").param("i", room).query(String::class.java).single() == "$name 2")
        val plan = JsonPath.read<Number>(
            post(TEACHER, "/plans", """{"name":"${ScheduleTestData.unique("Plano")}","classesPerWeek":3,"drumsPrice":300,"standardPrice":250}""")
                .andExpect { status { isCreated() } }.andReturn().response.contentAsString,
            "$.id",
        ).toLong()
        mockMvc.delete("/plans/$plan") { header("Authorization", "Bearer ${token(sub = TEACHER)}") }.andExpect { status { isNoContent() } }
        mockMvc.delete("/rooms/$room") { header("Authorization", "Bearer ${token(sub = TEACHER)}") }.andExpect { status { isNoContent() } }
        turnOff("catalog_manage")
        refused(post(TEACHER, "/rooms", """{"name":"${ScheduleTestData.unique("Sala")}"}"""))
    }

    @Test
    fun `a teacher edits the school name and contact but never sees or changes the CNPJ, the Pix key or the default payout`() {
        val school = jdbc.sql("select id, name, cnpj, city, phone, pix_key, default_payout_percentage::text as percentage from schools where name = 'Educação Musical'")
            .query { rs, _ -> listOf(rs.getLong("id"), rs.getString("name"), rs.getString("cnpj"), rs.getString("city"), rs.getString("phone"), rs.getString("pix_key"), rs.getString("percentage")) }
            .single()
        try {
            jdbc.sql("update schools set pix_key = 'pix-da-escola' where id = :id").param("id", school[0]).update()
            val body = """{"name":"Nome Novo","city":"Fortaleza","phone":"85999990000"}"""
            refused(get(TEACHER, "/school"))
            refused(put(TEACHER, "/school/profile", body))
            put(TEACHER, "/school", """{"name":"X","cnpj":"11444777000161","defaultPayoutPercentage":1}""").andExpect { status { isForbidden() } }
            turnOn("school_edit")
            val own = get(TEACHER, "/school").andExpect { status { isOk() } }.andReturn().response.contentAsString
            check(JsonPath.read<Any?>(own, "$.cnpj") == null && JsonPath.read<Any?>(own, "$.pixKey") == null) { own }
            check(JsonPath.read<Number>(own, "$.defaultPayoutPercentage").toDouble() == 0.0) { own }
            val saved = put(TEACHER, "/school/profile", body).andExpect { status { isOk() } }.andReturn().response.contentAsString
            check(JsonPath.read<Any?>(saved, "$.cnpj") == null && JsonPath.read<Any?>(saved, "$.pixKey") == null) { saved }
            val after = jdbc.sql("select name, city, cnpj, pix_key, default_payout_percentage::text as percentage from schools where id = :id")
                .param("id", school[0])
                .query { rs, _ -> listOf(rs.getString("name"), rs.getString("city"), rs.getString("cnpj"), rs.getString("pix_key"), rs.getString("percentage")) }
                .single()
            check(after == listOf("Nome Novo", "Fortaleza", school[2], "pix-da-escola", school[6])) { "the school after the teacher saved: $after" }
            val owner = get(OWNER, "/school").andExpect { status { isOk() } }.andReturn().response.contentAsString
            check(JsonPath.read<Any?>(owner, "$.pixKey") == "pix-da-escola") { owner }
        } finally {
            jdbc.sql("update schools set name = :name, cnpj = :cnpj, city = :city, phone = :phone, pix_key = :pix, default_payout_percentage = cast(:percentage as numeric) where id = :id")
                .param("id", school[0]).param("name", school[1]).param("cnpj", school[2]).param("city", school[3])
                .param("phone", school[4]).param("pix", school[5]).param("percentage", school[6])
                .update()
        }
    }

    @Test
    fun `a teacher with the catalog switch cannot delete an instrument that teachers teach`() {
        turnOn("catalog_manage")
        val created = post(OWNER, "/instruments", """{"name":"${ScheduleTestData.unique("Instr")}","priceTier":"standard"}""")
            .andExpect { status { isCreated() } }.andReturn().response.contentAsString
        val instrument = JsonPath.read<Number>(created, "$.id").toLong()
        val teacher = ScheduleTestData.teacherOf(jdbc, TEACHER)
        jdbc.sql("insert into teacher_instruments (teacher_id, instrument_id, school_id) values (:t, :i, (select school_id from teachers where id = :t))")
            .param("t", teacher).param("i", instrument).update()
        mockMvc.delete("/instruments/$instrument") { header("Authorization", "Bearer ${token(sub = TEACHER)}") }
            .andExpect {
                status { isConflict() }
                jsonPath("$.message") { value("Este instrumento está ligado a professores. Só o administrador pode excluí-lo.") }
            }
        mockMvc.delete("/instruments/$instrument") { header("Authorization", "Bearer ${token(sub = OWNER)}") }.andExpect { status { isNoContent() } }
    }

    @Test
    fun `a teacher manages teacher records without seeing pay, Pix keys or logins when the admin allows it`() {
        ScheduleTestData.teacherOf(jdbc, TEACHER)
        val other = ScheduleTestData.teacher(jdbc, ScheduleTestData.unique("Colega"))
        jdbc.sql("update teachers set pix_key = 'pix-do-colega', payout_percentage = 37 where id = :id").param("id", other).update()
        refused(get(TEACHER, "/teachers"))
        refused(post(TEACHER, "/teachers", """{"name":"${ScheduleTestData.unique("Novo")}"}"""))
        turnOn("teachers_manage")
        val list = get(TEACHER, "/teachers").andExpect { status { isOk() } }.andReturn().response.contentAsString
        check(!list.contains("pix-do-colega") && JsonPath.read<List<Number>>(list, "$.teachers[?(@.id == $other)].payoutPercentage").single().toDouble() == 0.0) { list }
        val name = ScheduleTestData.unique("Novo")
        val created = post(TEACHER, "/teachers", """{"name":"$name","phone":"85988887777","pixKey":"pix-injetado","payoutPercentage":99}""")
            .andExpect { status { isCreated() } }.andReturn().response.contentAsString
        val id = JsonPath.read<Number>(created, "$.id").toLong()
        val saved = jdbc.sql("select pix_key, payout_percentage::text as percentage from teachers where id = :id").param("id", id)
            .query { rs, _ -> rs.getString("pix_key") to rs.getString("percentage") }.single()
        val schoolDefault = jdbc.sql("select default_payout_percentage::text from schools where name = 'Educação Musical'").query(String::class.java).single()
        check(saved.first == null && saved.second == schoolDefault) { "a teacher set the pay of a new teacher: $saved" }
        put(TEACHER, "/teachers/$id", """{"name":"$name 2","pixKey":"pix-injetado","payoutPercentage":99,"active":false}""").andExpect { status { isOk() } }
        val edited = jdbc.sql("select name, pix_key, payout_percentage::text as percentage, active from teachers where id = :id").param("id", id)
            .query { rs, _ -> listOf(rs.getString("name"), rs.getString("pix_key"), rs.getString("percentage"), rs.getBoolean("active")) }.single()
        check(edited == listOf("$name 2", null, saved.second, false)) { "after the edit: $edited" }
        put(TEACHER, "/teachers/$other", """{"name":"Trocado"}""").andExpect { status { isOk() } }
        check(jdbc.sql("select pix_key from teachers where id = :id").param("id", other).query(String::class.java).single() == "pix-do-colega")
        check(jdbc.sql("select payout_percentage::text from teachers where id = :id").param("id", other).query(String::class.java).single() == "37.00")
        post(TEACHER, "/teachers/$id/invite", """{"email":"a@b.com"}""").andExpect { status { isForbidden() } }
        mockMvc.delete("/teachers/$id") { header("Authorization", "Bearer ${token(sub = TEACHER)}") }.andExpect { status { isNoContent() } }
        mockMvc.delete("/teachers/$other") { header("Authorization", "Bearer ${token(sub = TEACHER)}") }.andExpect { status { isNoContent() } }
    }
}
