package br.com.escolamusica.api.schools

import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.BadRequestException
import br.com.escolamusica.api.shared.web.ConflictException
import org.springframework.dao.DuplicateKeyException
import org.springframework.stereotype.Service

@Service
class SchoolService(
    private val db: UserDatabase,
    private val repository: SchoolRepository,
) {
    fun create(token: UserToken, name: String, typedCnpj: String): NewSchool = db.asUser(token) { sql ->
        if (!Cnpj.isValid(typedCnpj)) throw BadRequestException("CNPJ inválido. Confira os 14 números.")
        if (repository.hasAnyRole(sql)) throw ConflictException("Seu login já pertence a uma escola.")
        val clean = name.trim()
        val cnpj = Cnpj.digitsOf(typedCnpj)
        val id = try {
            repository.create(sql, clean, cnpj)
        } catch (e: DuplicateKeyException) {
            throw ConflictException("Já existe uma escola com este CNPJ.")
        }
        NewSchool(id, clean, cnpj)
    }
}
