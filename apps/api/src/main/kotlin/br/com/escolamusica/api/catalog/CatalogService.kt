package br.com.escolamusica.api.catalog

import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.security.UserToken
import org.springframework.stereotype.Service

@Service
class CatalogService(private val db: UserDatabase, private val repository: CatalogRepository) {

    fun instruments(token: UserToken): List<Instrument> = db.asUser(token) { sql -> repository.instruments(sql, sql.caller.schoolId) }

    fun rooms(token: UserToken): List<Room> = db.asUser(token) { sql -> repository.rooms(sql, sql.caller.schoolId) }

    fun plans(token: UserToken): List<Plan> = db.asUser(token) { sql -> repository.plans(sql, sql.caller.schoolId) }
}
