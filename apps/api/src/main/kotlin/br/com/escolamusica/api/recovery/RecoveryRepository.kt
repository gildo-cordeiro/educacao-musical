package br.com.escolamusica.api.recovery

import br.com.escolamusica.api.shared.database.ServiceSql
import org.springframework.stereotype.Repository
import java.util.UUID

enum class TokenPurpose(val value: String) { RESET("reset"), CONFIRM_EMAIL("confirm_email"), CHANGE_EMAIL("change_email") }

data class ProfileEmail(val email: String, val confirmed: Boolean)

data class ConsumedToken(val userId: UUID, val email: String)

@Repository
class RecoveryRepository {

    fun confirmedUserIdOf(sql: ServiceSql, login: String): UUID? =
        sql.sql("select id from auth.users where lower(email) = :email and email_confirmed_at is not null")
            .param("email", login)
            .query(UUID::class.java)
            .optional()
            .orElse(null)

    fun userIdOf(sql: ServiceSql, login: String): UUID? =
        sql.sql("select id from auth.users where lower(email) = :email")
            .param("email", login)
            .query(UUID::class.java)
            .optional()
            .orElse(null)

    fun updateTeacherPhone(sql: ServiceSql, userId: UUID, phone: String) {
        sql.sql("update teachers set phone = :phone where profile_id = :id").param("phone", phone).param("id", userId).update()
    }

    fun loginOf(sql: ServiceSql, userId: UUID): String? =
        sql.sql("select email from auth.users where id = :id")
            .param("id", userId)
            .query(String::class.java)
            .optional()
            .orElse(null)

    fun nameOf(sql: ServiceSql, userId: UUID): String? =
        sql.sql("select name from profiles where id = :id")
            .param("id", userId)
            .query(String::class.java)
            .optional()
            .orElse(null)

    fun profileEmailOf(sql: ServiceSql, userId: UUID): ProfileEmail? =
        sql.sql("select email, confirmed_at is not null as confirmed from profile_emails where user_id = :id")
            .param("id", userId)
            .query { rs, _ -> ProfileEmail(rs.getString("email"), rs.getBoolean("confirmed")) }
            .optional()
            .orElse(null)

    fun saveProfileEmail(sql: ServiceSql, userId: UUID, email: String) {
        sql.sql(
            """
            insert into profile_emails (user_id, email) values (:id, :email)
            on conflict (user_id) do update
              set email = excluded.email,
                  confirmed_at = case when profile_emails.email = excluded.email then profile_emails.confirmed_at else null end
            """,
        )
            .param("id", userId)
            .param("email", email)
            .update()
    }

    fun confirmProfileEmail(sql: ServiceSql, userId: UUID, email: String): Boolean =
        sql.sql("update profile_emails set confirmed_at = now() where user_id = :id and email = :email")
            .param("id", userId)
            .param("email", email)
            .update() > 0

    fun issuedWithin(sql: ServiceSql, userId: UUID, purpose: TokenPurpose, seconds: Int): Boolean =
        sql.sql(
            """
            select exists (select 1 from password_reset_tokens
                            where user_id = :id and purpose = :purpose and created_at > now() - make_interval(secs => cast(:seconds as double precision)))
            """,
        )
            .param("id", userId)
            .param("purpose", purpose.value)
            .param("seconds", seconds.toDouble())
            .query(Boolean::class.java)
            .single()

    fun deleteUnused(sql: ServiceSql, userId: UUID, purpose: TokenPurpose) {
        sql.sql("delete from password_reset_tokens where user_id = :id and purpose = :purpose and used_at is null")
            .param("id", userId)
            .param("purpose", purpose.value)
            .update()
    }

    fun insertToken(sql: ServiceSql, userId: UUID, purpose: TokenPurpose, email: String, hash: String, validSeconds: Long) {
        sql.sql(
            """
            insert into password_reset_tokens (user_id, purpose, email, token_hash, expires_at)
            values (:id, :purpose, :email, :hash, now() + make_interval(secs => cast(:seconds as double precision)))
            """,
        )
            .param("id", userId)
            .param("purpose", purpose.value)
            .param("email", email)
            .param("hash", hash)
            .param("seconds", validSeconds.toDouble())
            .update()
    }

    fun consume(sql: ServiceSql, hash: String, purpose: TokenPurpose): ConsumedToken? =
        sql.sql(
            """
            update password_reset_tokens set used_at = now()
             where token_hash = :hash and purpose = :purpose and used_at is null and expires_at > now()
            returning user_id, email
            """,
        )
            .param("hash", hash)
            .param("purpose", purpose.value)
            .query { rs, _ -> ConsumedToken(rs.getObject("user_id", UUID::class.java), rs.getString("email")) }
            .optional()
            .orElse(null)

    fun restore(sql: ServiceSql, hash: String) {
        sql.sql("update password_reset_tokens set used_at = null where token_hash = :hash").param("hash", hash).update()
    }

    fun revokeSessions(sql: ServiceSql, userId: UUID) {
        sql.sql("delete from auth.sessions where user_id = :id").param("id", userId).update()
    }
}
