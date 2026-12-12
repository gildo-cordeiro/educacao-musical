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

/**
 * Starts, once for all tests, a PostgreSQL built from `supabase/migrations` the same way as `supabase/tests/run.sh`,
 * and a stand-in for Supabase's JWKS endpoint that publishes a test signing key.
 */
@SpringBootTest
@AutoConfigureMockMvc
abstract class ApiTestBase {

    @Autowired
    lateinit var mockMvc: MockMvc

    @Autowired
    lateinit var jdbc: JdbcClient

    companion object {
        val OWNER: UUID = UUID.fromString("00000000-0000-0000-0000-000000000001")
        val TEACHER: UUID = UUID.fromString("00000000-0000-0000-0000-000000000002")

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
            // One connection, so a test can see whether a request left anything behind on it.
            registry.add("spring.datasource.hikari.maximum-pool-size") { 1 }
        }

        /** A token shaped like Supabase's access tokens, signed with [key]. */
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
            // The trigger on auth.users creates the profiles: the first login is the owner, the next a teacher.
            psql("-c", "insert into auth.users (id, email) values ('$OWNER', 'dono@example.com')")
            psql("-c", "insert into auth.users (id, email, raw_user_meta_data) values ('$TEACHER', 'prof@example.com', '{\"name\": \"Ana\"}')")
        }
    }
}
