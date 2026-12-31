package br.com.escolamusica.api

import com.nimbusds.jose.JWSAlgorithm
import com.nimbusds.jose.JWSHeader
import com.nimbusds.jose.crypto.ECDSASigner
import com.nimbusds.jose.jwk.Curve
import com.nimbusds.jose.jwk.ECKey
import com.nimbusds.jose.jwk.JWKSet
import com.nimbusds.jose.jwk.gen.ECKeyGenerator
import com.nimbusds.jwt.JWTClaimsSet
import com.nimbusds.jwt.SignedJWT
import com.sun.net.httpserver.HttpServer
import org.junit.jupiter.api.BeforeEach
import org.springframework.beans.factory.annotation.Autowired
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc
import org.springframework.boot.test.context.SpringBootTest
import org.springframework.jdbc.core.simple.JdbcClient
import org.springframework.test.context.DynamicPropertyRegistry
import org.springframework.test.context.DynamicPropertySource
import org.springframework.test.web.servlet.MockMvc
import org.testcontainers.containers.PostgreSQLContainer
import org.testcontainers.utility.MountableFile
import java.io.File
import java.net.InetSocketAddress
import java.time.Instant
import java.util.Date
import java.util.UUID

@SpringBootTest
@AutoConfigureMockMvc
abstract class ApiTestBase {

    @Autowired
    lateinit var mockMvc: MockMvc

    @Autowired
    lateinit var jdbc: JdbcClient

    @BeforeEach
    fun connectFakeLogin() {
        FakeGoTrue.jdbc = jdbc
    }

    companion object {
        val OWNER: UUID = UUID.fromString("00000000-0000-0000-0000-000000000001")
        val TEACHER: UUID = UUID.fromString("00000000-0000-0000-0000-000000000002")
        val OTHER_TEACHER: UUID = UUID.fromString("00000000-0000-0000-0000-000000000003")
        val OWNER_WHO_TEACHES: UUID = UUID.fromString("00000000-0000-0000-0000-000000000004")
        val ENDED: UUID = UUID.fromString("00000000-0000-0000-0000-000000000005")
        val NO_SCHOOL: UUID = UUID.fromString("00000000-0000-0000-0000-000000000006")
        val OWNER_B: UUID = UUID.fromString("00000000-0000-0000-0000-00000000000b")
        val NEW_LOGIN: UUID = UUID.fromString("00000000-0000-0000-0000-00000000000c")
        val OTHER_NEW_LOGIN: UUID = UUID.fromString("00000000-0000-0000-0000-00000000000d")
        val THIRD_NEW_LOGIN: UUID = UUID.fromString("00000000-0000-0000-0000-00000000000e")
        val FOURTH_NEW_LOGIN: UUID = UUID.fromString("00000000-0000-0000-0000-000000000010")
        val SAME_CNPJ_LOGIN: UUID = UUID.fromString("00000000-0000-0000-0000-00000000000f")

        const val JOBS_TOKEN = "job-secret"

        val signingKey: ECKey = ECKeyGenerator(Curve.P_256).keyID("test-key").generate()
        private val jwks: HttpServer = startJwksServer()
        val supabaseUrl = "http://localhost:${jwks.address.port}"
        val issuer = "$supabaseUrl/auth/v1"

        private val postgres = PostgreSQLContainer("postgres:17").withUsername("postgres").also {
            it.withCopyFileToContainer(MountableFile.forHostPath(System.getProperty("supabaseDir")), "/supabase")
            it.start()
            buildDatabase(it)
        }

        @JvmStatic
        @DynamicPropertySource
        fun properties(registry: DynamicPropertyRegistry) {
            registry.add("spring.datasource.url", postgres::getJdbcUrl)
            registry.add("spring.datasource.username", postgres::getUsername)
            registry.add("spring.datasource.password", postgres::getPassword)
            registry.add("supabase.url") { supabaseUrl }
            registry.add("supabase.secret-key") { "test-secret" }
            registry.add("jobs.token") { JOBS_TOKEN }
            registry.add("brevo.api-key") { "test-brevo" }
            registry.add("brevo.sender-email") { "escola@example.com" }
            registry.add("brevo.base-url") { "$supabaseUrl/brevo" }
            registry.add("recovery.site-url") { "https://site.example" }
            registry.add("recovery.minimum-response-millis") { 0 }
            registry.add("spring.datasource.hikari.maximum-pool-size") { 1 }
        }

        fun token(
            sub: UUID? = OWNER,
            issuer: String = this.issuer,
            audience: String = "authenticated",
            expiresAt: Instant = Instant.now().plusSeconds(300),
            key: ECKey = signingKey,
        ): String {
            val claims = JWTClaimsSet.Builder()
                .issuer(issuer)
                .audience(audience)
                .expirationTime(Date.from(expiresAt))
                .issueTime(Date.from(Instant.now().minusSeconds(60)))
                .claim("role", "authenticated")
                .apply { if (sub != null) subject(sub.toString()) }
                .build()
            val jwt = SignedJWT(JWSHeader.Builder(JWSAlgorithm.ES256).keyID(key.keyID).build(), claims)
            jwt.sign(ECDSASigner(key))
            return jwt.serialize()
        }

        private fun startJwksServer(): HttpServer {
            val body = JWKSet(signingKey.toPublicJWK()).toString().toByteArray()
            return HttpServer.create(InetSocketAddress("localhost", 0), 0).apply {
                createContext("/auth/v1/.well-known/jwks.json") { exchange ->
                    exchange.responseHeaders.add("Content-Type", "application/json")
                    exchange.sendResponseHeaders(200, body.size.toLong())
                    exchange.responseBody.use { it.write(body) }
                }
                createContext("/auth/v1/admin", FakeGoTrue::handle)
                createContext("/auth/v1/token", FakeGoTrue::token)
                createContext("/brevo/v3/smtp/email", FakeBrevo::handle)
                start()
            }
        }

        private fun buildDatabase(db: PostgreSQLContainer<*>) {
            fun psql(vararg args: String) {
                val result = db.execInContainer("psql", "-U", "postgres", "-d", db.databaseName, "-q", "-v", "ON_ERROR_STOP=1", *args)
                check(result.exitCode == 0) { "psql ${args.joinToString(" ")} failed: ${result.stderr}" }
            }
            psql("-c", "create role authenticated", "-c", "create role anon")
            psql("-f", "/supabase/tests/auth_stub.sql")
            val migrations = File(System.getProperty("supabaseDir"), "migrations").listFiles { f -> f.name.endsWith(".sql") }!!
            migrations.sortedBy { it.name }.forEach { psql("-f", "/supabase/migrations/${it.name}") }
            psql("-f", "/supabase/tests/test_logins.sql")
            psql("-c", "insert into auth.users (id, email) values ('$OWNER', 'dono@example.com')")
            psql("-c", "insert into auth.users (id, email, raw_user_meta_data) values ('$TEACHER', 'prof@example.com', '{\"name\": \"Ana\"}')")
            psql("-c", "insert into auth.users (id, email, raw_user_meta_data) values ('$OTHER_TEACHER', 'prof2@example.com', '{\"name\": \"Bia\"}')")
            psql("-c", "insert into auth.users (id, email, raw_user_meta_data) values ('$OWNER_WHO_TEACHES', 'gil@example.com', '{\"name\": \"Gil\"}')")
            psql("-c", "insert into user_roles (school_id, user_id, role) select school_id, user_id, 'owner' from user_roles where user_id = '$OWNER_WHO_TEACHES'")
            psql("-c", "insert into auth.users (id, email) values ('$ENDED', 'saiu@example.com')")
            psql("-c", "update user_roles set left_at = now() where user_id = '$ENDED'")
            psql("-c", "insert into schools (name) values ('Escola B')")
            psql("-c", "insert into auth.users (id, email, raw_user_meta_data) values ('$OWNER_B', 'dono-b@example.com', '{\"name\": \"Bruno\"}')")
            psql("-c", "insert into user_roles (school_id, user_id, role) select id, '$OWNER_B', 'owner' from schools where name = 'Escola B'")
            psql("-c", "insert into rooms (name, school_id) select 'Sala B', id from schools where name = 'Escola B'")
            psql("-c", "insert into auth.users (id, email) values ('$NO_SCHOOL', 'sem-escola@example.com')")
            psql("-c", "insert into auth.users (id, email, raw_user_meta_data) values ('$NEW_LOGIN', 'nova@example.com', '{\"name\": \"Nina\"}')")
            psql("-c", "insert into auth.users (id, email) values ('$OTHER_NEW_LOGIN', 'nova2@example.com')")
            psql("-c", "insert into auth.users (id, email) values ('$THIRD_NEW_LOGIN', 'nova3@example.com')")
            psql("-c", "insert into auth.users (id, email) values ('$FOURTH_NEW_LOGIN', 'nova5@example.com')")
            psql("-c", "insert into auth.users (id, email) values ('$SAME_CNPJ_LOGIN', 'nova4@example.com')")
        }
    }
}
