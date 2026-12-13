package br.com.escolamusica.api.shared.database

import br.com.escolamusica.api.shared.security.Caller
import br.com.escolamusica.api.shared.security.Role
import br.com.escolamusica.api.shared.web.ForbiddenException
import org.springframework.jdbc.core.simple.JdbcClient
import java.util.UUID

class UserSql internal constructor(private val jdbc: JdbcClient) {

    private var open = true

    internal fun close() {
        open = false
    }

    fun sql(query: String): JdbcClient.StatementSpec {
        check(open) { "UserSql used after its transaction ended" }
        return jdbc.sql(query)
    }

    val caller: Caller by lazy {
        sql("select p.id, p.role::text as role, current_school_id() as school_id from profiles p where p.id = auth.uid()")
            .query { rs, _ ->
                Caller(
                    userId = rs.getObject("id", UUID::class.java),
                    role = Role.of(rs.getString("role")),
                    schoolId = rs.getLong("school_id").takeUnless { rs.wasNull() },
                )
            }
            .optional()
            .orElseThrow { ForbiddenException("Seu login não tem um perfil no app.") }
    }
}
