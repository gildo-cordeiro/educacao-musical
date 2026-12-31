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

    fun find(sql: UserSql, schoolId: Long): SchoolSettings? =
        sql.sql("select id, name, cnpj, city, phone, pix_key, default_payout_percentage, accent_color from schools where id = :id")
            .param("id", schoolId)
            .query { rs, _ ->
                SchoolSettings(
                    id = rs.getLong("id"),
                    name = rs.getString("name"),
                    cnpj = rs.getString("cnpj"),
                    city = rs.getString("city"),
                    phone = rs.getString("phone"),
                    pixKey = rs.getString("pix_key"),
                    defaultPayoutPercentage = rs.getBigDecimal("default_payout_percentage"),
                    accentColor = rs.getString("accent_color"),
                )
            }
            .optional()
            .orElse(null)

    fun update(sql: ServiceSql, schoolId: Long, settings: SchoolSettings) {
        sql.sql(
            """
            update schools set name = :name, cnpj = :cnpj, city = :city, phone = :phone, pix_key = :pixKey,
                   default_payout_percentage = :percentage, accent_color = :accentColor
             where id = :id
            """,
        )
            .param("id", schoolId)
            .param("name", settings.name)
            .param("cnpj", settings.cnpj)
            .param("city", settings.city)
            .param("phone", settings.phone)
            .param("pixKey", settings.pixKey)
            .param("percentage", settings.defaultPayoutPercentage)
            .param("accentColor", settings.accentColor)
            .update()
    }

    fun updateProfile(sql: ServiceSql, schoolId: Long, profile: SchoolProfile) {
        sql.sql("update schools set name = :name, city = :city, phone = :phone, accent_color = :accentColor where id = :id")
            .param("id", schoolId)
            .param("name", profile.name)
            .param("city", profile.city)
            .param("phone", profile.phone)
            .param("accentColor", profile.accentColor)
            .update()
    }

    fun findLogo(sql: UserSql, schoolId: Long): SchoolLogo? =
        sql.sql("select logo, logo_content_type from schools where id = :id and logo is not null")
            .param("id", schoolId)
            .query { rs, _ -> SchoolLogo(rs.getString("logo_content_type"), rs.getBytes("logo")) }
            .optional()
            .orElse(null)

    fun saveLogo(sql: ServiceSql, schoolId: Long, logo: SchoolLogo?) {
        sql.sql("update schools set logo = :logo, logo_content_type = :contentType where id = :id")
            .param("id", schoolId)
            .param("logo", logo?.bytes)
            .param("contentType", logo?.contentType)
            .update()
    }
}
