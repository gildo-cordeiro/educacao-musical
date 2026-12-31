package br.com.escolamusica.api.profiles

import br.com.escolamusica.api.shared.database.ServiceSql
import br.com.escolamusica.api.shared.database.UserSql
import br.com.escolamusica.api.shared.security.Role
import org.springframework.stereotype.Repository
import java.util.UUID

@Repository
class ProfileRepository {

    fun findCaller(sql: UserSql): ProfileRow? =
        sql.sql(
            """
            select p.id, p.name, s.id as school_id, s.name as school_name, s.accent_color,
                   array(select r.role::text from user_roles r
                          where r.user_id = p.id and r.left_at is null order by r.role) as roles
              from profiles p left join schools s on s.id = current_school_id()
             where p.id = auth.uid()
            """,
        )
            .query { rs, _ ->
                @Suppress("UNCHECKED_CAST")
                val roles = (rs.getArray("roles").array as Array<String>).map(Role::of).toSet()
                ProfileRow(
                    id = rs.getObject("id", UUID::class.java),
                    name = rs.getString("name"),
                    roles = roles,
                    school = rs.getLong("school_id").takeUnless { rs.wasNull() }?.let { School(it, rs.getString("school_name"), rs.getString("accent_color")) },
                )
            }
            .optional()
            .orElse(null)

    fun teacherIdOf(sql: UserSql): Long? =
        sql.sql("select my_teacher_id()").query { rs, _ -> rs.getObject(1) as Long? }.list().firstOrNull()

    fun rename(sql: ServiceSql, userId: UUID, name: String) {
        sql.sql("update profiles set name = :name where id = :id").param("name", name).param("id", userId).update()
    }
}

data class ProfileRow(val id: UUID, val name: String, val roles: Set<Role>, val school: School?)
