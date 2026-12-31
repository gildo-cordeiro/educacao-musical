package br.com.escolamusica.api.shared.database

import br.com.escolamusica.api.shared.security.Caller
import br.com.escolamusica.api.shared.security.Permissions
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
        val row = sql(
            """
            select array(select role::text from user_roles where user_id = auth.uid() and left_at is null) as roles,
                   current_school_id() as school
            """,
        ).query { rs, _ ->
            @Suppress("UNCHECKED_CAST")
            val roles = (rs.getArray("roles").array as Array<String>).map(Role::of).toSet()
            roles to rs.getLong("school").takeUnless { rs.wasNull() }
        }.single()
        val (held, school) = row
        Caller.resolve(userId, held, school, requestedRole)
    }

    val permissions: Permissions by lazy {
        val caller = caller
        Permissions(caller.role, if (caller.isOwner) emptyMap() else teacherPermissionOverrides(caller.schoolId))
    }
}
