package br.com.escolamusica.api.teachers

import br.com.escolamusica.api.shared.database.ServiceSql
import br.com.escolamusica.api.shared.database.UserSql
import org.springframework.stereotype.Repository
import java.util.UUID

@Repository
class TeacherInviteRepository {

    fun find(sql: UserSql, schoolId: Long, teacherId: Long): TeacherToInvite? =
        sql.sql("select name, profile_id, school_id from teachers where id = :id and school_id = :school")
            .param("id", teacherId)
            .param("school", schoolId)
            .query { rs, _ -> TeacherToInvite(rs.getString("name"), rs.getObject("profile_id", UUID::class.java), rs.getLong("school_id")) }
            .optional()
            .orElse(null)

    fun loginBelongsToOther(sql: ServiceSql, teacherId: Long, email: String): Boolean =
        sql.sql(
            """
            select exists (select 1 from teachers t join auth.users u on u.id = t.profile_id
                            where lower(u.email) = :email and t.id <> :id)
            """,
        )
            .param("email", email)
            .param("id", teacherId)
            .query(Boolean::class.java)
            .single()

    fun userIdOf(sql: ServiceSql, email: String): UUID? =
        sql.sql("select id from auth.users where lower(email) = :email")
            .param("email", email)
            .query(UUID::class.java)
            .optional()
            .orElse(null)

    fun holdsRoleOutside(sql: ServiceSql, userId: UUID, schoolId: Long): Boolean =
        sql.sql("select exists (select 1 from user_roles where user_id = :user and school_id <> :school and left_at is null)")
            .param("user", userId)
            .param("school", schoolId)
            .query(Boolean::class.java)
            .single()

    fun link(sql: ServiceSql, teacherId: Long, userId: UUID) {
        sql.sql("update teachers set profile_id = :user where id = :id").param("user", userId).param("id", teacherId).update()
        sql.sql("update profiles set role = 'teacher' where id = :user and role <> 'owner'").param("user", userId).update()
        sql.sql("select join_teacher_school(:id, :user)").param("id", teacherId).param("user", userId).query().singleRow()
    }
}
