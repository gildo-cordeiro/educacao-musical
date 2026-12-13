package br.com.escolamusica.api.shared.database

import br.com.escolamusica.api.shared.security.Caller
import br.com.escolamusica.api.shared.security.Role
import org.springframework.jdbc.core.simple.JdbcClient
import java.util.UUID

class UserSql internal constructor(private val jdbc: JdbcClient, private val userId: UUID, private val requestedRole: Role?) : SqlSession {

    private var open = true

    internal fun close() {
        open = false
    }

    override fun sql(query: String): JdbcClient.StatementSpec {
        check(open) { "UserSql used after its transaction ended" }
        return jdbc.sql(query)
    }

    val caller: Caller by lazy {
        val held = sql("select role::text from user_roles where user_id = auth.uid() and left_at is null")
            .query(String::class.java)
            .list()
            .map(Role::of)
            .toSet()
        val school = sql("select current_school_id() as id").query { rs, _ -> rs.getLong("id").takeUnless { rs.wasNull() } }.list().firstOrNull()
        Caller.resolve(userId, held, school, requestedRole)
    }
}
