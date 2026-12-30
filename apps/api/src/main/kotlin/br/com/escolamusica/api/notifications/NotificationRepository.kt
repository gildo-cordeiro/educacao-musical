package br.com.escolamusica.api.notifications

import br.com.escolamusica.api.notifications.webpush.PushTarget
import br.com.escolamusica.api.shared.database.ServiceSql
import java.math.BigDecimal
import java.time.LocalDate
import java.util.UUID
import org.springframework.stereotype.Repository

data class StoredVapidKeys(val publicKey: String, val publicJwk: String, val privateJwk: String)

data class Amount(val count: Int, val total: BigDecimal)

data class LessonToday(val teacherId: Long, val startTime: String, val roomName: String)

data class TrialToday(val teacherId: Long?, val name: String, val time: String)

data class TeacherTarget(val teacherId: Long, val target: PushTarget)

data class MoneySummary(val dueToday: Amount, val overdue: Amount, val payoutsToPay: Amount)

@Repository
class NotificationRepository {

    fun findKeys(sql: ServiceSql): StoredVapidKeys? =
        sql.sql("select public_key, public_jwk::text, private_jwk::text from push_keys")
            .query { rs, _ -> StoredVapidKeys(rs.getString(1), rs.getString(2), rs.getString(3)) }
            .optional()
            .orElse(null)

    fun insertKeys(sql: ServiceSql, keys: StoredVapidKeys) {
        sql.sql(
            """
            insert into push_keys (id, public_key, public_jwk, private_jwk)
            values (1, :publicKey, cast(:publicJwk as jsonb), cast(:privateJwk as jsonb))
            on conflict (id) do nothing
            """,
        )
            .param("publicKey", keys.publicKey)
            .param("publicJwk", keys.publicJwk)
            .param("privateJwk", keys.privateJwk)
            .update()
    }

    fun saveSubscription(sql: ServiceSql, userId: UUID, endpoint: String, p256dh: String, auth: String) {
        sql.sql(
            """
            insert into push_subscriptions (user_id, endpoint, p256dh, auth)
            values (:user, :endpoint, :p256dh, :auth)
            on conflict (endpoint) do update
               set user_id = excluded.user_id, p256dh = excluded.p256dh, auth = excluded.auth, created_at = now()
            """,
        )
            .param("user", userId)
            .param("endpoint", endpoint)
            .param("p256dh", p256dh)
            .param("auth", auth)
            .update()
    }

    fun deleteSubscription(sql: ServiceSql, userId: UUID, endpoint: String) {
        sql.sql("delete from push_subscriptions where endpoint = :endpoint and user_id = :user")
            .param("endpoint", endpoint)
            .param("user", userId)
            .update()
    }

    fun deleteSubscriptions(sql: ServiceSql, ids: List<Long>) {
        if (ids.isEmpty()) return
        sql.sql("delete from push_subscriptions where id in (:ids)").param("ids", ids).update()
    }

    fun schoolsToSummarize(sql: ServiceSql, today: LocalDate): List<Long> =
        sql.sql(
            """
            select s.id from schools s
             where not exists (select 1 from daily_summary_runs r where r.school_id = s.id and r.day = :today)
               and exists (select 1 from user_roles m join push_subscriptions p on p.user_id = m.user_id
                            where m.school_id = s.id and m.role in ('owner', 'teacher') and m.left_at is null)
             order by s.id
            """,
        )
            .param("today", today)
            .query(Long::class.java)
            .list()

    fun moneySummary(sql: ServiceSql, schoolId: Long, today: LocalDate): MoneySummary =
        MoneySummary(
            dueToday = amount(sql, "select count(*), coalesce(sum(amount), 0) from invoices where school_id = :school and status = 'open' and due_date = :today", schoolId, today),
            overdue = amount(sql, "select count(*), coalesce(sum(amount), 0) from invoices where school_id = :school and status = 'open' and due_date < :today", schoolId, today),
            payoutsToPay = amount(sql, "select count(*), coalesce(sum(amount), 0) from payouts where school_id = :school and status = 'pending'", schoolId, today),
        )

    fun markRun(sql: ServiceSql, schoolId: Long, today: LocalDate): Boolean =
        sql.sql("insert into daily_summary_runs (school_id, day) values (:school, :today) on conflict do nothing")
            .param("school", schoolId)
            .param("today", today)
            .update() > 0

    fun ownerSubscriptions(sql: ServiceSql, schoolId: Long): List<PushTarget> =
        sql.sql(
            """
            select s.id, s.endpoint, s.p256dh, s.auth
              from push_subscriptions s
             where exists (select 1 from user_roles m
                            where m.user_id = s.user_id and m.school_id = :school and m.role = 'owner' and m.left_at is null)
             order by s.id
            """,
        )
            .param("school", schoolId)
            .query { rs, _ -> PushTarget(rs.getLong("id"), rs.getString("endpoint"), rs.getString("p256dh"), rs.getString("auth")) }
            .list()

    fun lessonsToday(sql: ServiceSql, schoolId: Long, today: LocalDate): List<LessonToday> =
        sql.sql(
            """
            select l.teacher_id, l.start_time, r.name as room_name
              from lessons l
              join rooms r on r.id = l.room_id
             where l.school_id = :school and l.date = :today and l.status <> 'cancelled'
             order by l.start_time, l.id
            """,
        )
            .param("school", schoolId)
            .param("today", today)
            .query { rs, _ -> LessonToday(rs.getLong("teacher_id"), rs.getString("start_time").take(TIME_LENGTH), rs.getString("room_name")) }
            .list()

    fun trialsToday(sql: ServiceSql, schoolId: Long, today: LocalDate, zone: String): List<TrialToday> =
        sql.sql(
            """
            select teacher_id, name, to_char(trial_class_at at time zone :zone, 'HH24:MI') as time
              from leads
             where school_id = :school and status = 'scheduled'
               and (trial_class_at at time zone :zone)::date = :today
             order by trial_class_at, id
            """,
        )
            .param("school", schoolId)
            .param("today", today)
            .param("zone", zone)
            .query { rs, _ -> TrialToday(rs.getLong("teacher_id").takeUnless { rs.wasNull() }, rs.getString("name"), rs.getString("time")) }
            .list()

    fun teacherSubscriptions(sql: ServiceSql, schoolId: Long): List<TeacherTarget> =
        sql.sql(
            """
            select s.id, s.endpoint, s.p256dh, s.auth, t.id as teacher_id
              from push_subscriptions s
              join teachers t on t.profile_id = s.user_id and t.school_id = :school
             where exists (select 1 from user_roles m
                            where m.user_id = s.user_id and m.school_id = :school and m.role = 'teacher' and m.left_at is null)
               and not exists (select 1 from user_roles m
                                where m.user_id = s.user_id and m.school_id = :school and m.role = 'owner' and m.left_at is null)
             order by s.id
            """,
        )
            .param("school", schoolId)
            .query { rs, _ ->
                TeacherTarget(rs.getLong("teacher_id"), PushTarget(rs.getLong("id"), rs.getString("endpoint"), rs.getString("p256dh"), rs.getString("auth")))
            }
            .list()

    private fun amount(sql: ServiceSql, query: String, schoolId: Long, today: LocalDate): Amount =
        sql.sql(query).param("school", schoolId).param("today", today)
            .query { rs, _ -> Amount(rs.getInt(1), rs.getBigDecimal(2)) }
            .single()

    private companion object {
        const val TIME_LENGTH = 5
    }
}
