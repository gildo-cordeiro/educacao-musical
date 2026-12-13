package br.com.escolamusica.api.schools

import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.BadRequestException
import br.com.escolamusica.api.shared.web.ConflictException
import org.springframework.stereotype.Service

@Service
class SchoolService(
    private val db: UserDatabase,
    private val repository: SchoolRepository,
) {
    fun create(token: UserToken, name: String, taxId: String): NewSchool = db.asUser(token) { sql ->
        if (!Cnpj.isValid(taxId)) throw BadRequestException("CNPJ inválido. Confira os 14 números.")
        if (repository.hasAnyRole(sql)) throw ConflictException("Seu login já pertence a uma escola.")
        val clean = name.trim()
        val cnpj = Cnpj.digitsOf(taxId)
        NewSchool(repository.create(sql, clean, cnpj), clean, cnpj)
    }
}
