package br.com.escolamusica.api.teachers

import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.security.UserToken
import org.springframework.stereotype.Service

@Service
class TeacherService(private val db: UserDatabase, private val repository: TeacherRepository) {

    fun list(token: UserToken): List<TeacherDetails> = db.asUser(token) { sql ->
        val caller = sql.caller
        caller.requireOwner()
        val instruments = repository.instrumentsOf(sql, caller.schoolId)
        repository.list(sql, caller.schoolId).map { TeacherDetails(it, instruments[it.id].orEmpty()) }
    }
}
