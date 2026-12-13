package br.com.escolamusica.api.schools

import br.com.escolamusica.api.shared.database.ServiceSql
import br.com.escolamusica.api.shared.database.UserSql
import org.springframework.stereotype.Repository
import java.util.UUID

@Repository
class SchoolRepository {

    fun hasAnyRole(sql: UserSql): Boolean =
        sql.sql("select exists (select 1 from user_roles where user_id = auth.uid())").query(Boolean::class.java).single()

    fun create(sql: ServiceSql, userId: UUID, name: String, cnpj: String): Long {
        val school = sql.sql("insert into schools (name, cnpj) values (:name, :cnpj) returning id")
            .param("name", name)
            .param("cnpj", cnpj)
            .query(Long::class.java)
            .single()
        sql.sql("insert into user_roles (school_id, user_id, role) values (:school, :user, 'owner')")
            .param("school", school)
            .param("user", userId)
            .update()
        sql.sql("update profiles set role = 'owner' where id = :user").param("user", userId).update()
        return school
    }
}
