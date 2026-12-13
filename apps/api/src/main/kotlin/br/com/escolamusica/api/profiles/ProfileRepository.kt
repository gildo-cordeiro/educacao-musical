package br.com.escolamusica.api.profiles

import br.com.escolamusica.api.shared.database.UserSql
import br.com.escolamusica.api.shared.security.Role
import org.springframework.stereotype.Repository
import java.util.UUID

@Repository
class ProfileRepository {

    fun findCaller(sql: UserSql): Profile? =
        sql.sql(
            """
            select p.id, p.name, p.role::text as role, s.id as school_id, s.name as school_name
              from profiles p left join schools s on s.id = current_school_id()
             where p.id = auth.uid()
            """,
        )
            .query { rs, _ ->
                Profile(
                    id = rs.getObject("id", UUID::class.java),
                    name = rs.getString("name"),
                    role = Role.of(rs.getString("role")),
                    school = rs.getLong("school_id").takeUnless { rs.wasNull() }?.let { School(it, rs.getString("school_name")) },
                )
            }
            .optional()
            .orElse(null)
}
