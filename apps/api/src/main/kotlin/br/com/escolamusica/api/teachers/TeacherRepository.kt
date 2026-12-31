package br.com.escolamusica.api.teachers

import br.com.escolamusica.api.shared.database.UserSql
import org.springframework.stereotype.Repository
import java.math.BigDecimal
import java.sql.Types

@Repository
class TeacherRepository {

    fun list(sql: UserSql, schoolId: Long): List<TeacherRow> =
        sql.sql(
            """
            select id, name, phone, pix_key, payout_percentage, active, profile_id is not null as has_login
              from teachers where school_id = :school order by name
            """,
        )
            .param("school", schoolId)
            .query { rs, _ ->
                TeacherRow(
                    rs.getLong("id"),
                    rs.getString("name"),
                    rs.getString("phone"),
                    rs.getString("pix_key"),
                    rs.getBigDecimal("payout_percentage"),
                    rs.getBoolean("active"),
                    rs.getBoolean("has_login"),
                )
            }
            .list()

    fun logins(sql: UserSql): Map<Long, Pair<String, Boolean>> =
        sql.sql("select teacher_id, email, invite_pending from teacher_emails()")
            .query { rs, _ -> rs.getLong("teacher_id") to (rs.getString("email") to rs.getBoolean("invite_pending")) }
            .list()
            .toMap()

    fun instrumentsOf(sql: UserSql, schoolId: Long): Map<Long, List<TeacherInstrument>> =
        sql.sql(
            """
            select ti.teacher_id, i.id, i.name
              from teacher_instruments ti
              join instruments i on i.id = ti.instrument_id
             where i.school_id = :school
             order by i.name
            """,
        )
            .param("school", schoolId)
            .query { rs, _ -> rs.getLong("teacher_id") to TeacherInstrument(rs.getLong("id"), rs.getString("name")) }
            .list()
            .groupBy({ it.first }, { it.second })

    fun insert(sql: UserSql, teacher: SaveTeacher): Long =
        sql.sql(
            """
            insert into teachers (name, phone, pix_key, payout_percentage, active)
            values (:name, :phone, :pix, :percentage, :active)
            returning id
            """,
        )
            .param("name", teacher.name)
            .param("phone", teacher.phone)
            .param("pix", teacher.pixKey)
            .param("percentage", teacher.payoutPercentage)
            .param("active", teacher.active)
            .query(Long::class.java)
            .single()

    fun update(sql: UserSql, schoolId: Long, id: Long, teacher: SaveTeacher): Int =
        sql.sql(
            """
            update teachers set name = :name, phone = :phone, pix_key = :pix, payout_percentage = :percentage, active = :active
             where id = :id and school_id = :school
            """,
        )
            .param("name", teacher.name)
            .param("phone", teacher.phone)
            .param("pix", teacher.pixKey)
            .param("percentage", teacher.payoutPercentage)
            .param("active", teacher.active)
            .param("id", id)
            .param("school", schoolId)
            .update()

    fun delete(sql: UserSql, schoolId: Long, id: Long): Int =
        sql.sql("delete from teachers where id = :id and school_id = :school")
            .param("id", id)
            .param("school", schoolId)
            .update()

    fun countInstruments(sql: UserSql, schoolId: Long, ids: List<Long>): Long =
        sql.sql("select count(*) from instruments where school_id = :school and id in (:ids)")
            .param("school", schoolId)
            .param("ids", ids)
            .query(Long::class.java)
            .single()

    fun replaceInstruments(sql: UserSql, teacherId: Long, ids: List<Long>) {
        sql.sql("delete from teacher_instruments where teacher_id = :teacher")
            .param("teacher", teacherId)
            .update()
        ids.forEach {
            sql.sql("insert into teacher_instruments (teacher_id, instrument_id) values (:teacher, :instrument)")
                .param("teacher", teacherId)
                .param("instrument", it)
                .update()
        }
    }

    fun directory(sql: UserSql): List<TeacherRow> =
        sql.sql("select id, name, phone, active, has_login from teacher_directory()")
            .query { rs, _ ->
                TeacherRow(
                    id = rs.getLong("id"),
                    name = rs.getString("name"),
                    phone = rs.getString("phone"),
                    pixKey = null,
                    payoutPercentage = BigDecimal.ZERO,
                    active = rs.getBoolean("active"),
                    hasLogin = rs.getBoolean("has_login"),
                )
            }
            .list()

    fun directoryInstruments(sql: UserSql): Map<Long, List<TeacherInstrument>> =
        sql.sql("select teacher_id, instrument_id, instrument_name from teacher_directory_instruments()")
            .query { rs, _ -> rs.getLong("teacher_id") to TeacherInstrument(rs.getLong("instrument_id"), rs.getString("instrument_name")) }
            .list()
            .groupBy({ it.first }, { it.second })

    fun saveAsTeacher(sql: UserSql, id: Long?, teacher: SaveTeacher): Long =
        sql.sql("select teacher_save(:id, :name, :phone, :active, cast(:instruments as bigint[]))")
            .param("id", id, Types.BIGINT)
            .param("name", teacher.name)
            .param("phone", teacher.phone)
            .param("active", teacher.active)
            .param("instruments", teacher.instrumentIds.joinToString(",", "{", "}"))
            .query(Long::class.java)
            .single()

    fun removeAsTeacher(sql: UserSql, id: Long) {
        sql.sql("select teacher_remove(:id)")
            .param("id", id)
            .query { _, _ -> }
            .list()
    }
}
