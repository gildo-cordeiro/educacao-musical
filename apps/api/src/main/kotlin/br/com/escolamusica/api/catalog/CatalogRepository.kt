package br.com.escolamusica.api.catalog

import br.com.escolamusica.api.shared.database.UserSql
import org.springframework.stereotype.Repository

@Repository
class CatalogRepository {

    fun instruments(sql: UserSql, schoolId: Long): List<Instrument> =
        sql.sql("select id, name, price_tier::text as price_tier from instruments where school_id = :school order by name")
            .param("school", schoolId)
            .query { rs, _ -> Instrument(rs.getLong("id"), rs.getString("name"), rs.getString("price_tier")) }
            .list()

    fun rooms(sql: UserSql, schoolId: Long): List<Room> =
        sql.sql("select id, name from rooms where school_id = :school order by name")
            .param("school", schoolId)
            .query { rs, _ -> Room(rs.getLong("id"), rs.getString("name")) }
            .list()

    fun plans(sql: UserSql, schoolId: Long): List<Plan> =
        sql.sql(
            """
            select id, name, classes_per_week, drums_price, standard_price
              from plans where school_id = :school order by classes_per_week, name
            """,
        )
            .param("school", schoolId)
            .query { rs, _ ->
                Plan(
                    rs.getLong("id"),
                    rs.getString("name"),
                    rs.getInt("classes_per_week"),
                    rs.getBigDecimal("drums_price"),
                    rs.getBigDecimal("standard_price"),
                )
            }
            .list()
}
