package br.com.escolamusica.api.schools

import br.com.escolamusica.api.shared.database.ServiceDatabase
import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.BadRequestException
import br.com.escolamusica.api.shared.web.ConflictException
import br.com.escolamusica.api.shared.web.NotFoundException
import org.springframework.dao.DuplicateKeyException
import org.springframework.stereotype.Service

@Service
class SchoolService(
    private val db: UserDatabase,
    private val service: ServiceDatabase,
    private val repository: SchoolRepository,
) {
    fun create(token: UserToken, name: String, typedCnpj: String): NewSchool {
        if (!Cnpj.isValid(typedCnpj)) throw BadRequestException("CNPJ inválido. Confira os 14 números.")
        db.asUser(token) { sql ->
            if (repository.hasAnyRole(sql)) throw ConflictException("Seu login já pertence a uma escola.")
        }
        val cnpj = Cnpj.digitsOf(typedCnpj)
        val id = try {
            service.run { sql -> repository.create(sql, token.userId, name, cnpj) }
        } catch (e: DuplicateKeyException) {
            throw ConflictException("Já existe uma escola com este CNPJ.")
        }
        return NewSchool(id, name, cnpj)
    }

    fun settings(token: UserToken): SchoolSettings = db.asUser(token) { sql ->
        val caller = sql.caller
        caller.requireOwner()
        repository.find(sql, caller.schoolId) ?: throw NotFoundException("Escola não encontrada.")
    }

    fun update(token: UserToken, settings: SchoolSettings): SchoolSettings {
        if (!Cnpj.isValid(settings.cnpj.orEmpty())) throw BadRequestException("CNPJ inválido. Confira os 14 números.")
        val schoolId = db.asUser(token) { sql ->
            sql.caller.also { it.requireOwner() }.schoolId
        }
        val saved = settings.copy(id = schoolId, cnpj = Cnpj.digitsOf(settings.cnpj.orEmpty()))
        try {
            service.run { sql -> repository.update(sql, schoolId, saved) }
        } catch (e: DuplicateKeyException) {
            throw ConflictException("Já existe uma escola com este CNPJ.")
        }
        return saved
    }
}
