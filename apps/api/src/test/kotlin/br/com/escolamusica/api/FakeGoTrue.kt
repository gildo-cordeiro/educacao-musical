package br.com.escolamusica.api

import com.fasterxml.jackson.databind.ObjectMapper
import com.sun.net.httpserver.HttpExchange
import org.springframework.jdbc.core.simple.JdbcClient
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.CopyOnWriteArrayList

object FakeGoTrue {

    class User(val id: UUID, var email: String, var confirmed: Boolean, val metadata: MutableMap<String, Any?>, var password: String? = null)

    private val mapper = ObjectMapper()
    private val users = ConcurrentHashMap<UUID, User>()

    lateinit var jdbc: JdbcClient
    val calls = CopyOnWriteArrayList<String>()

    fun reset() {
        users.clear()
        calls.clear()
    }

    fun addUser(id: UUID, email: String, confirmed: Boolean = true, needsPassword: Boolean = false, password: String? = null) {
        users[id] = User(id, email, confirmed, if (needsPassword) mutableMapOf("needs_password" to true) else mutableMapOf(), password)
        jdbc.sql("insert into auth.users (id, email) values (:id, :email) on conflict (id) do update set email = excluded.email")
            .param("id", id).param("email", email).update()
        jdbc.sql("update auth.users set email_confirmed_at = case when :confirmed then now() else null end where id = :id")
            .param("confirmed", confirmed).param("id", id).update()
    }

    fun user(id: UUID): User? = users[id]

    fun byEmail(email: String): User? = users.values.firstOrNull { it.email == email }

    fun handle(exchange: HttpExchange) {
        val path = exchange.requestURI.path.removePrefix("/auth/v1/admin")
        calls += "${exchange.requestMethod} ${path.replace(Regex("[0-9a-f-]{36}"), "{id}")}"
        val (status, body) = try {
            if (exchange.requestHeaders.getFirst("apikey") != "test-secret") 401 to mapOf("msg" to "bad key") else route(exchange, path)
        } catch (e: Exception) {
            500 to mapOf("msg" to e.toString())
        }
        val bytes = mapper.writeValueAsBytes(body)
        exchange.responseHeaders.add("Content-Type", "application/json")
        exchange.sendResponseHeaders(status, bytes.size.toLong())
        exchange.responseBody.use { it.write(bytes) }
    }

    fun token(exchange: HttpExchange) {
        calls += "POST /token"
        val input = mapper.readTree(exchange.requestBody.readAllBytes())
        val user = byEmail(input.path("email").asText())
        val ok = exchange.requestHeaders.getFirst("apikey") == "test-secret" && user?.password != null && user.password == input.path("password").asText()
        val (status, body) = if (ok) 200 to mapOf("access_token" to "x") else 400 to mapOf("error_code" to "invalid_credentials")
        val bytes = mapper.writeValueAsBytes(body)
        exchange.responseHeaders.add("Content-Type", "application/json")
        exchange.sendResponseHeaders(status, bytes.size.toLong())
        exchange.responseBody.use { it.write(bytes) }
    }

    private fun route(exchange: HttpExchange, path: String): Pair<Int, Any> {
        val input = exchange.requestBody.readAllBytes().takeIf { it.isNotEmpty() }?.let { mapper.readTree(it) }
        val id = Regex("^/users/([0-9a-f-]{36})$").find(path)?.groupValues?.get(1)?.let(UUID::fromString)
        return when {
            id != null && exchange.requestMethod == "GET" -> users[id]?.let { 200 to render(it) } ?: (404 to mapOf("msg" to "not found"))
            id != null && exchange.requestMethod == "PUT" -> {
                val user = users[id] ?: return 404 to mapOf("msg" to "not found")
                val email = input?.path("email")?.takeIf { it.isTextual }?.asText()
                if (email != null) {
                    if (users.values.any { it.email == email && it.id != id }) return 422 to mapOf("error_code" to "email_exists")
                    user.email = email
                    jdbc.sql("update auth.users set email = :email where id = :id").param("email", email).param("id", id).update()
                }
                input?.path("password")?.takeIf { it.isTextual }?.asText()?.let { password ->
                    if (password == user.password) return 422 to mapOf("error_code" to "same_password")
                    user.password = password
                }
                input?.path("user_metadata")?.takeIf { it.isObject }?.let {
                    user.metadata.clear()
                    user.metadata.putAll(mapper.convertValue(it, Map::class.java).mapKeys { e -> e.key.toString() })
                }
                200 to render(user)
            }
            id != null && exchange.requestMethod == "DELETE" -> {
                users.remove(id)
                jdbc.sql("delete from auth.users where id = :id").param("id", id).update()
                200 to emptyMap<String, Any>()
            }
            path == "/generate_link" && exchange.requestMethod == "POST" -> generateLink(requireNotNull(input))
            else -> 404 to mapOf("msg" to "no route")
        }
    }

    private fun generateLink(input: com.fasterxml.jackson.databind.JsonNode): Pair<Int, Any> {
        val type = input.path("type").asText()
        val email = input.path("email").asText()
        val existing = byEmail(email)
        val user = when (type) {
            "invite" -> {
                if (existing?.confirmed == true) return 422 to mapOf("error_code" to "email_exists")
                existing ?: User(UUID.randomUUID(), email, false, mutableMapOf()).also {
                    it.metadata.putAll(mapper.convertValue(input.path("data"), Map::class.java).mapKeys { e -> e.key.toString() })
                    addUser(it.id, email, confirmed = false)
                    users[it.id] = it
                }
            }
            "recovery" -> existing ?: return 404 to mapOf("error_code" to "user_not_found")
            else -> return 400 to mapOf("error_code" to "bad_type")
        }
        return 200 to render(user) + ("email_otp" to "123456")
    }

    private fun render(user: User): Map<String, Any?> = mapOf(
        "id" to user.id.toString(),
        "email" to user.email,
        "email_confirmed_at" to if (user.confirmed) "2026-12-13T10:00:00.123456+00:00" else null,
        "user_metadata" to user.metadata,
    )
}
