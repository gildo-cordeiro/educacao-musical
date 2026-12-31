package br.com.escolamusica.api.shared.supabase

import br.com.escolamusica.api.shared.security.SupabaseProperties
import br.com.escolamusica.api.shared.web.ServiceUnavailableException
import com.fasterxml.jackson.databind.JsonNode
import com.fasterxml.jackson.databind.ObjectMapper
import org.springframework.http.HttpStatusCode
import org.springframework.http.MediaType
import org.springframework.http.client.JdkClientHttpRequestFactory
import org.springframework.stereotype.Component
import org.springframework.web.client.RestClient
import java.net.http.HttpClient
import java.time.Duration
import java.time.Instant
import java.time.OffsetDateTime
import java.util.UUID

data class AuthUser(
    val id: UUID,
    val email: String?,
    val confirmedAt: Instant?,
    val metadata: Map<String, Any?>,
) {
    val needsPassword: Boolean get() = metadata["needs_password"] == true
}

data class GeneratedLink(val user: AuthUser, val code: String?)

class AuthAdminException(val errorCode: String?, message: String) : RuntimeException(message)

interface AuthAdmin {
    fun getUser(id: UUID): AuthUser?
    fun updateEmail(id: UUID, email: String)
    fun updateMetadata(id: UUID, metadata: Map<String, Any?>)
    fun updatePassword(id: UUID, password: String, metadata: Map<String, Any?>)
    fun generateLink(type: String, email: String, data: Map<String, Any?> = emptyMap()): GeneratedLink
    fun deleteUser(id: UUID)
    fun passwordMatches(email: String, password: String): Boolean
}

@Component
class SupabaseAuthAdmin(private val supabase: SupabaseProperties, private val mapper: ObjectMapper) : AuthAdmin {

    private val client: RestClient by lazy {
        val http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build()
        RestClient.builder()
            .baseUrl("${supabase.url.trimEnd('/')}/auth/v1/admin")
            .requestFactory(JdkClientHttpRequestFactory(http).apply { setReadTimeout(Duration.ofSeconds(10)) })
            .defaultHeader("apikey", secretKey())
            .defaultHeader("Authorization", "Bearer ${secretKey()}")
            .build()
    }

    override fun getUser(id: UUID): AuthUser? {
        val (status, body) = call { client.get().uri("/users/{id}", id) }
        if (status == 404) return null
        return userOf(ok(status, body))
    }

    override fun updateEmail(id: UUID, email: String) {
        val (status, body) = call { client.put().uri("/users/{id}", id).json(mapOf("email" to email, "email_confirm" to true)) }
        ok(status, body)
    }

    override fun updateMetadata(id: UUID, metadata: Map<String, Any?>) {
        val (status, body) = call { client.put().uri("/users/{id}", id).json(mapOf("user_metadata" to metadata)) }
        ok(status, body)
    }

    override fun updatePassword(id: UUID, password: String, metadata: Map<String, Any?>) {
        val (status, body) = call { client.put().uri("/users/{id}", id).json(mapOf("password" to password, "user_metadata" to metadata)) }
        ok(status, body)
    }

    override fun generateLink(type: String, email: String, data: Map<String, Any?>): GeneratedLink {
        val payload = buildMap<String, Any?> {
            put("type", type)
            put("email", email)
            if (data.isNotEmpty()) put("data", data)
        }
        val (status, body) = call { client.post().uri("/generate_link").json(payload) }
        val json = ok(status, body)
        return GeneratedLink(userOf(json), json.path("email_otp").takeIf { it.isTextual }?.asText())
    }

    override fun deleteUser(id: UUID) {
        val (status, body) = call { client.delete().uri("/users/{id}", id) }
        ok(status, body)
    }

    override fun passwordMatches(email: String, password: String): Boolean {
        val response = RestClient.builder()
            .baseUrl("${supabase.url.trimEnd('/')}/auth/v1")
            .requestFactory(JdkClientHttpRequestFactory(HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build()).apply { setReadTimeout(Duration.ofSeconds(10)) })
            .build()
            .post()
            .uri("/token?grant_type=password")
            .header("apikey", secretKey())
            .json(mapOf("email" to email, "password" to password))
            .exchange { _, answer -> answer.statusCode.value() to answer.body.readBytes().toString(Charsets.UTF_8) }
        val (status, body) = response ?: error("no answer from the login service")
        if (status == 200) return true
        val code = runCatching { mapper.readTree(body).path("error_code").asText() }.getOrDefault("")
        if (status == 400 && code == "invalid_credentials") return false
        throw AuthAdminException(code.ifBlank { null }, "login service answered $status (${code.ifBlank { "no code" }})")
    }

    private fun secretKey(): String =
        supabase.secretKey.ifBlank { throw ServiceUnavailableException("O acesso ao login da escola não está configurado.") }

    private fun RestClient.RequestBodySpec.json(body: Any) = contentType(MediaType.APPLICATION_JSON).body(body)

    private fun call(request: () -> RestClient.RequestHeadersSpec<*>): Pair<Int, String> =
        request().exchange { _, response -> response.statusCode.value() to response.body.readBytes().toString(Charsets.UTF_8) }
            ?: error("no answer from the login service")

    private fun ok(status: Int, body: String): JsonNode {
        val json = if (body.isBlank()) mapper.createObjectNode() else mapper.readTree(body)
        if (!HttpStatusCode.valueOf(status).is2xxSuccessful) {
            val code = json.path("error_code").takeIf { it.isTextual }?.asText()
            throw AuthAdminException(code, "login service answered $status (${code ?: "no code"})")
        }
        return json
    }

    private fun userOf(json: JsonNode): AuthUser = AuthUser(
        id = UUID.fromString(json.path("id").asText()),
        email = json.path("email").takeIf { it.isTextual }?.asText(),
        confirmedAt = json.path("email_confirmed_at").takeIf { it.isTextual }?.let { OffsetDateTime.parse(it.asText()).toInstant() },
        metadata = json.path("user_metadata").let { node ->
            @Suppress("UNCHECKED_CAST")
            if (node.isObject) mapper.convertValue(node, Map::class.java) as Map<String, Any?> else emptyMap()
        },
    )
}
