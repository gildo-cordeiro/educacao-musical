package br.com.escolamusica.api.profiles

import org.springframework.jdbc.core.simple.JdbcClient
import org.springframework.stereotype.Repository
import java.util.UUID

data class Profile(val id: UUID, val name: String, val role: String, val schoolId: Long?, val schoolName: String?)

@Repository
class ProfileRepository {

    fun findCaller(sql: JdbcClient): Profile? =
        sql.sql(
            """
            select p.id, p.name, p.role::text as role, s.id as school_id, s.name as school_name
              from profiles p left join schools s on s.id = current_school_id()
             where p.id = auth.uid()
            """,
        )
            .query(Profile::class.java)
            .optional()
            .orElse(null)
}
