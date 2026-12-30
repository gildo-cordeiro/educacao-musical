package br.com.escolamusica.api.catalog

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.ScheduleTestData
import br.com.escolamusica.api.ScheduleTestData.unique
import com.jayway.jsonpath.JsonPath
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.delete
import org.springframework.test.web.servlet.post
import org.springframework.test.web.servlet.put
import java.util.UUID

class CatalogWriteTest : ApiTestBase() {

    private fun post(user: UUID, path: String, json: String): ResultActionsDsl = mockMvc.post(path) {
        header("Authorization", "Bearer ${token(sub = user)}")
        contentType = MediaType.APPLICATION_JSON
        content = json
    }

    private fun put(user: UUID, path: String, json: String): ResultActionsDsl = mockMvc.put(path) {
        header("Authorization", "Bearer ${token(sub = user)}")
        contentType = MediaType.APPLICATION_JSON
        content = json
    }

    private fun delete(user: UUID, path: String): ResultActionsDsl = mockMvc.delete(path) {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    private fun idOf(result: ResultActionsDsl): Long {
        val body = result.andExpect { status { isCreated() } }.andReturn().response.contentAsString
        return JsonPath.read<Number>(body, "$.id").toLong()
    }

    private fun count(sql: String, vararg params: Pair<String, Any>): Long =
        jdbc.sql(sql).params(params.toMap()).query(Long::class.java).single()

    @Test
    fun `the owner creates, changes and deletes an instrument`() {
        val name = unique("Instr")
        val id = idOf(post(OWNER, "/instruments", """{"name":"$name","priceTier":"drums"}"""))
        check(count("select count(*) from instruments where id = :i and price_tier = 'drums'", "i" to id) == 1L)
        val renamed = unique("Instr")
        put(OWNER, "/instruments/$id", """{"name":"$renamed","priceTier":"standard"}""").andExpect { status { isOk() } }
        check(count("select count(*) from instruments where id = :i and name = :n and price_tier = 'standard'", "i" to id, "n" to renamed) == 1L)
        delete(OWNER, "/instruments/$id").andExpect { status { isNoContent() } }
        check(count("select count(*) from instruments where id = :i", "i" to id) == 0L)
        delete(OWNER, "/instruments/$id").andExpect { status { isNotFound() } }
    }

    @Test
    fun `the owner creates and changes a room and a plan`() {
        val room = idOf(post(OWNER, "/rooms", """{"name":"${unique("Sala")}"}"""))
        val newRoomName = unique("Sala")
        put(OWNER, "/rooms/$room", """{"name":"$newRoomName"}""").andExpect { status { isOk() } }
        check(count("select count(*) from rooms where id = :r and name = :n", "r" to room, "n" to newRoomName) == 1L)
        val plan = idOf(post(OWNER, "/plans", """{"name":"${unique("Plano")}","classesPerWeek":2,"drumsPrice":600.00,"standardPrice":520.50}"""))
        check(count("select count(*) from plans where id = :p and classes_per_week = 2 and standard_price = 520.50", "p" to plan) == 1L)
        put(OWNER, "/plans/$plan", """{"name":"${unique("Plano")}","classesPerWeek":3,"drumsPrice":700,"standardPrice":600}""")
            .andExpect { status { isOk() } }
        check(count("select count(*) from plans where id = :p and classes_per_week = 3 and drums_price = 700", "p" to plan) == 1L)
        delete(OWNER, "/plans/$plan").andExpect { status { isNoContent() } }
        delete(OWNER, "/rooms/$room").andExpect { status { isNoContent() } }
    }

    @Test
    fun `teachers and logins of other schools cannot write the catalog`() {
        val room = ScheduleTestData.room(jdbc, unique("Sala"))
        val plan = ScheduleTestData.plan(jdbc, unique("Plano"), 1)
        val instrument = ScheduleTestData.instrument(jdbc)
        listOf(TEACHER, OTHER_TEACHER).forEach { user ->
            post(user, "/rooms", """{"name":"X"}""").andExpect { status { isForbidden() } }
            put(user, "/rooms/$room", """{"name":"X"}""").andExpect { status { isForbidden() } }
            delete(user, "/rooms/$room").andExpect { status { isForbidden() } }
            post(user, "/plans", """{"name":"X","classesPerWeek":1,"drumsPrice":1,"standardPrice":1}""").andExpect { status { isForbidden() } }
            put(user, "/plans/$plan", """{"name":"X","classesPerWeek":1,"drumsPrice":1,"standardPrice":1}""").andExpect { status { isForbidden() } }
            delete(user, "/plans/$plan").andExpect { status { isForbidden() } }
            post(user, "/instruments", """{"name":"X","priceTier":"standard"}""").andExpect { status { isForbidden() } }
            put(user, "/instruments/$instrument", """{"name":"X","priceTier":"standard"}""").andExpect { status { isForbidden() } }
            delete(user, "/instruments/$instrument").andExpect { status { isForbidden() } }
        }
        put(OWNER_B, "/rooms/$room", """{"name":"X"}""").andExpect { status { isNotFound() } }
        delete(OWNER_B, "/rooms/$room").andExpect { status { isNotFound() } }
        put(OWNER_B, "/plans/$plan", """{"name":"X","classesPerWeek":1,"drumsPrice":1,"standardPrice":1}""").andExpect { status { isNotFound() } }
        delete(OWNER_B, "/plans/$plan").andExpect { status { isNotFound() } }
        put(OWNER_B, "/instruments/$instrument", """{"name":"X","priceTier":"standard"}""").andExpect { status { isNotFound() } }
        delete(OWNER_B, "/instruments/$instrument").andExpect { status { isNotFound() } }
        check(count("select count(*) from rooms where id = :r and name <> 'X'", "r" to room) == 1L)
    }

    @Test
    fun `incomplete data gets a Portuguese message`() {
        post(OWNER, "/instruments", """{"name":"","priceTier":"standard"}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Informe o nome do instrumento.") }
        }
        post(OWNER, "/instruments", """{"name":"Ukulele","priceTier":"outro"}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Escolha o preço do instrumento: bateria ou padrão.") }
        }
        post(OWNER, "/rooms", """{"name":" "}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Informe o nome da sala.") }
        }
        post(OWNER, "/plans", """{"name":"Plano","classesPerWeek":9,"drumsPrice":10,"standardPrice":10}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("As aulas por semana vão de 1 a 7.") }
        }
        post(OWNER, "/plans", """{"name":"Plano","classesPerWeek":2,"drumsPrice":0,"standardPrice":10}""").andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("O preço da bateria precisa ser maior que zero.") }
        }
    }

    @Test
    fun `a repeated name in the same school is refused, and another school may reuse it`() {
        val name = unique("Sala")
        idOf(post(OWNER, "/rooms", """{"name":"$name"}"""))
        post(OWNER, "/rooms", """{"name":"${name.uppercase()}"}""").andExpect {
            status { isConflict() }
            jsonPath("$.message") { value("Esse cadastro já existe.") }
        }
        idOf(post(OWNER_B, "/rooms", """{"name":"$name"}"""))
    }
}
