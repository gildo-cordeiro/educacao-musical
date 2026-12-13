package br.com.escolamusica.api.schools

import br.com.escolamusica.api.shared.database.ServiceDatabase
import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.BadRequestException
import br.com.escolamusica.api.shared.web.ConflictException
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
}
