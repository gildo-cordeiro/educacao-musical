package br.com.escolamusica.api.teachers

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.ScheduleTestData
import br.com.escolamusica.api.ScheduleTestData.unique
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
        list(OWNER).andExpect {
            status { isOk() }
            jsonPath("$.teachers[?(@.id == $teacher)].payoutPercentage") { value(listOf(50.0)) }
            jsonPath("$.teachers[?(@.id == $teacher)].hasLogin") { value(listOf(false)) }
            jsonPath("$.teachers[?(@.id == $teacher)].instruments[0].id") { value(listOf(instrument.toInt())) }
            jsonPath("$.teachers[?(@.id == $teacherB)]") { isEmpty() }
        }
        list(OWNER_B).andExpect { jsonPath("$.teachers[?(@.id == $teacher)]") { isEmpty() } }
        list(TEACHER).andExpect { status { isForbidden() } }
        list(OTHER_TEACHER).andExpect { status { isForbidden() } }
        list(null).andExpect { status { isUnauthorized() } }
    }
}
