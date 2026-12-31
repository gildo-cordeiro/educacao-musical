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

    fun insertInstrument(sql: UserSql, instrument: SaveInstrument): Long =
        sql.sql("insert into instruments (name, price_tier) values (:name, cast(:tier as price_tier)) returning id")
            .param("name", instrument.name)
            .param("tier", instrument.priceTier)
            .query(Long::class.java)
            .single()

    fun updateInstrument(sql: UserSql, schoolId: Long, id: Long, instrument: SaveInstrument): Int =
        sql.sql("update instruments set name = :name, price_tier = cast(:tier as price_tier) where id = :id and school_id = :school")
            .param("name", instrument.name)
            .param("tier", instrument.priceTier)
            .param("id", id)
            .param("school", schoolId)
            .update()

    fun deleteInstrument(sql: UserSql, schoolId: Long, id: Long): Int =
        sql.sql("delete from instruments where id = :id and school_id = :school")
            .param("id", id)
            .param("school", schoolId)
            .update()

    fun instrumentHasTeachers(sql: UserSql, schoolId: Long, id: Long): Boolean =
        sql.sql("select exists (select 1 from teacher_instruments where instrument_id = :id and school_id = :school)")
            .param("id", id)
            .param("school", schoolId)
            .query(Boolean::class.java)
            .single()

    fun insertRoom(sql: UserSql, room: SaveRoom): Long =
        sql.sql("insert into rooms (name) values (:name) returning id")
            .param("name", room.name)
            .query(Long::class.java)
            .single()

    fun updateRoom(sql: UserSql, schoolId: Long, id: Long, room: SaveRoom): Int =
        sql.sql("update rooms set name = :name where id = :id and school_id = :school")
            .param("name", room.name)
            .param("id", id)
            .param("school", schoolId)
            .update()

    fun deleteRoom(sql: UserSql, schoolId: Long, id: Long): Int =
        sql.sql("delete from rooms where id = :id and school_id = :school")
            .param("id", id)
            .param("school", schoolId)
            .update()

    fun insertPlan(sql: UserSql, plan: SavePlan): Long =
        sql.sql(
            """
            insert into plans (name, classes_per_week, drums_price, standard_price)
            values (:name, :perWeek, :drums, :standard)
            returning id
            """,
        )
            .param("name", plan.name)
            .param("perWeek", plan.classesPerWeek)
            .param("drums", plan.drumsPrice)
            .param("standard", plan.standardPrice)
            .query(Long::class.java)
            .single()

    fun updatePlan(sql: UserSql, schoolId: Long, id: Long, plan: SavePlan): Int =
        sql.sql(
            """
            update plans set name = :name, classes_per_week = :perWeek, drums_price = :drums, standard_price = :standard
             where id = :id and school_id = :school
            """,
        )
            .param("name", plan.name)
            .param("perWeek", plan.classesPerWeek)
            .param("drums", plan.drumsPrice)
            .param("standard", plan.standardPrice)
            .param("id", id)
            .param("school", schoolId)
            .update()

    fun deletePlan(sql: UserSql, schoolId: Long, id: Long): Int =
        sql.sql("delete from plans where id = :id and school_id = :school")
            .param("id", id)
            .param("school", schoolId)
            .update()
}
