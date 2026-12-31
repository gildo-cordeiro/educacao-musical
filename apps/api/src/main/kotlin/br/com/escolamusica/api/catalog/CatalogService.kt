package br.com.escolamusica.api.catalog

import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.database.UserSql
import br.com.escolamusica.api.shared.security.Permission
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.ConflictException
import br.com.escolamusica.api.shared.web.NotFoundException
import org.springframework.stereotype.Service

@Service
class CatalogService(private val db: UserDatabase, private val repository: CatalogRepository) {

    fun instruments(token: UserToken): List<Instrument> = db.asUser(token) { sql -> repository.instruments(sql, sql.caller.schoolId) }

    fun rooms(token: UserToken): List<Room> = db.asUser(token) { sql -> repository.rooms(sql, sql.caller.schoolId) }

    fun plans(token: UserToken): List<Plan> = db.asUser(token) { sql -> repository.plans(sql, sql.caller.schoolId) }

    fun createInstrument(token: UserToken, instrument: SaveInstrument): Long = db.asUser(token) { sql ->
        requireManage(sql)
        repository.insertInstrument(sql, instrument)
    }

    fun updateInstrument(token: UserToken, id: Long, instrument: SaveInstrument): Long = db.asUser(token) { sql ->
        val caller = sql.caller
        requireManage(sql)
        if (repository.updateInstrument(sql, caller.schoolId, id, instrument) == 0) throw NotFoundException(INSTRUMENT_NOT_FOUND)
        id
    }

    fun deleteInstrument(token: UserToken, id: Long) {
        db.asUser(token) { sql ->
            val caller = sql.caller
            requireManage(sql)
            if (!caller.isOwner && repository.instrumentHasTeachers(sql, caller.schoolId, id)) {
                throw ConflictException("Este instrumento está ligado a professores. Só o administrador pode excluí-lo.")
            }
            if (repository.deleteInstrument(sql, caller.schoolId, id) == 0) throw NotFoundException(INSTRUMENT_NOT_FOUND)
        }
    }

    fun createRoom(token: UserToken, room: SaveRoom): Long = db.asUser(token) { sql ->
        requireManage(sql)
        repository.insertRoom(sql, room)
    }

    fun updateRoom(token: UserToken, id: Long, room: SaveRoom): Long = db.asUser(token) { sql ->
        val caller = sql.caller
        requireManage(sql)
        if (repository.updateRoom(sql, caller.schoolId, id, room) == 0) throw NotFoundException(ROOM_NOT_FOUND)
        id
    }

    fun deleteRoom(token: UserToken, id: Long) {
        db.asUser(token) { sql ->
            val caller = sql.caller
            requireManage(sql)
            if (repository.deleteRoom(sql, caller.schoolId, id) == 0) throw NotFoundException(ROOM_NOT_FOUND)
        }
    }

    fun createPlan(token: UserToken, plan: SavePlan): Long = db.asUser(token) { sql ->
        requireManage(sql)
        repository.insertPlan(sql, plan)
    }

    fun updatePlan(token: UserToken, id: Long, plan: SavePlan): Long = db.asUser(token) { sql ->
        val caller = sql.caller
        requireManage(sql)
        if (repository.updatePlan(sql, caller.schoolId, id, plan) == 0) throw NotFoundException(PLAN_NOT_FOUND)
        id
    }

    fun deletePlan(token: UserToken, id: Long) {
        db.asUser(token) { sql ->
            val caller = sql.caller
            requireManage(sql)
            if (repository.deletePlan(sql, caller.schoolId, id) == 0) throw NotFoundException(PLAN_NOT_FOUND)
        }
    }

    private fun requireManage(sql: UserSql) {
        if (!sql.caller.isOwner) sql.permissions.require(Permission.CATALOG_MANAGE)
    }

    private companion object {
        const val INSTRUMENT_NOT_FOUND = "Instrumento não encontrado."
        const val ROOM_NOT_FOUND = "Sala não encontrada."
        const val PLAN_NOT_FOUND = "Plano não encontrado."
    }
}
