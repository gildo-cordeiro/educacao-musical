package br.com.escolamusica.api.schools

import br.com.escolamusica.api.shared.database.UserSql
import org.springframework.stereotype.Repository

@Repository
class SchoolRepository {

    fun hasAnyRole(sql: UserSql): Boolean =
        sql.sql("select exists (select 1 from user_roles where user_id = auth.uid())").query(Boolean::class.java).single()

    fun create(sql: UserSql, name: String, cnpj: String): Long =
        sql.sql("select create_school(:name, :cnpj)").param("name", name).param("cnpj", cnpj).query(Long::class.java).single()
}
