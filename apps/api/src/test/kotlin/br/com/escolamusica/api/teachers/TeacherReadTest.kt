package br.com.escolamusica.api.teachers

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.ScheduleTestData
import br.com.escolamusica.api.ScheduleTestData.unique
import com.jayway.jsonpath.JsonPath
import org.junit.jupiter.api.Test
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.get
import java.util.UUID

class TeacherReadTest : ApiTestBase() {

    private fun list(user: UUID?): ResultActionsDsl = mockMvc.get("/teachers") {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    @Test
    fun `the owner reads the teachers of the school with their instruments, and nobody else does`() {
        val teacher = ScheduleTestData.teacher(jdbc, unique("Prof"))
        val teacherB = ScheduleTestData.teacher(jdbc, unique("ProfB"), ScheduleTestData.SCHOOL_B)
        val instrument = ScheduleTestData.instrument(jdbc)
        jdbc.sql("insert into teacher_instruments (teacher_id, instrument_id) values (:t, :i)")
            .param("t", teacher).param("i", instrument).update()
        val body = list(OWNER).andExpect { status { isOk() } }.andReturn().response.contentAsString
        val found = JsonPath.read<List<Map<String, Any>>>(body, "$.teachers[?(@.id == $teacher)]")
        check(found.size == 1) { "expected one teacher, got $found" }
        val row = found.single()
        check((row["payoutPercentage"] as Number).toDouble() == 50.0) { "payoutPercentage in $row" }
        check(row["hasLogin"] == false) { "hasLogin in $row" }
        val instruments = row["instruments"] as List<*>
        check(instruments.size == 1 && ((instruments.single() as Map<*, *>)["id"] as Number).toLong() == instrument) { "instruments in $row" }
        check(JsonPath.read<List<Any>>(body, "$.teachers[?(@.id == $teacherB)]").isEmpty()) { "other school teacher in $body" }
        list(OWNER_B).andExpect { jsonPath("$.teachers[?(@.id == $teacher)]") { isEmpty() } }
        list(TEACHER).andExpect { status { isForbidden() } }
        list(OTHER_TEACHER).andExpect { status { isForbidden() } }
        list(null).andExpect { status { isUnauthorized() } }
    }

    @Test
    fun `the owner sees the login e-mail of a teacher with a login, and no one else does`() {
        val linked = ScheduleTestData.teacherOf(jdbc, TEACHER)
        val without = ScheduleTestData.teacher(jdbc, unique("Sem login"))
        val body = list(OWNER).andExpect { status { isOk() } }.andReturn().response.contentAsString
        val withLogin = JsonPath.read<List<Map<String, Any?>>>(body, "$.teachers[?(@.id == $linked)]").single()
        check(withLogin["loginEmail"] == "prof@example.com") { "loginEmail in $withLogin" }
        check(withLogin["invitePending"] is Boolean) { "invitePending in $withLogin" }
        val noLogin = JsonPath.read<List<Map<String, Any?>>>(body, "$.teachers[?(@.id == $without)]").single()
        check(noLogin["loginEmail"] == null && noLogin["invitePending"] == false) { "no login row $noLogin" }
        val other = list(OWNER_B).andReturn().response.contentAsString
        check(JsonPath.read<List<Any>>(other, "$.teachers[?(@.id == $linked)]").isEmpty()) { "other school saw the login" }
    }
}
