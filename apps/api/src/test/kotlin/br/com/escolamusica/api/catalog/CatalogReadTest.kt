package br.com.escolamusica.api.catalog

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.ScheduleTestData
import br.com.escolamusica.api.ScheduleTestData.unique
import org.junit.jupiter.api.Test
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.get
import java.util.UUID

class CatalogReadTest : ApiTestBase() {

    private fun get(path: String, user: UUID?): ResultActionsDsl = mockMvc.get(path) {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    @Test
    fun `the owner and a teacher read the rooms, plans and instruments of their school only`() {
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val roomB = ScheduleTestData.room(jdbc, unique("SalaB"), ScheduleTestData.SCHOOL_B)
        val plan = ScheduleTestData.plan(jdbc, unique("Plano"), 3)
        val planB = ScheduleTestData.plan(jdbc, unique("PlanoB"), 2, ScheduleTestData.SCHOOL_B)
        val instrument = ScheduleTestData.instrument(jdbc)
        listOf(OWNER, TEACHER).forEach { user ->
            get("/rooms", user).andExpect {
                status { isOk() }
                jsonPath("$.rooms[?(@.id == $room)]") { isNotEmpty() }
                jsonPath("$.rooms[?(@.id == $roomB)]") { isEmpty() }
            }
            get("/plans", user).andExpect {
                status { isOk() }
                jsonPath("$.plans[?(@.id == $plan)].classesPerWeek") { value(listOf(3)) }
                jsonPath("$.plans[?(@.id == $planB)]") { isEmpty() }
            }
            get("/instruments", user).andExpect {
                status { isOk() }
                jsonPath("$.instruments[?(@.id == $instrument)]") { isNotEmpty() }
            }
        }
        get("/rooms", OWNER_B).andExpect { jsonPath("$.rooms[?(@.id == $room)]") { isEmpty() } }
        get("/plans", OWNER_B).andExpect { jsonPath("$.plans[?(@.id == $plan)]") { isEmpty() } }
    }

    @Test
    fun `a login without a school or a token is refused`() {
        listOf("/rooms", "/plans", "/instruments").forEach {
            get(it, NO_SCHOOL).andExpect { status { isForbidden() } }
            get(it, null).andExpect { status { isUnauthorized() } }
        }
    }
}
