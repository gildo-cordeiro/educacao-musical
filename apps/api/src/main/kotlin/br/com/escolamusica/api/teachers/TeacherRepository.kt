package br.com.escolamusica.api.teachers

import br.com.escolamusica.api.shared.database.UserSql
import org.springframework.stereotype.Repository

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
}
