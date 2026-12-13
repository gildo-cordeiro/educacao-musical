package br.com.escolamusica.api.profiles

import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.NotFoundException
import org.springframework.stereotype.Service

@Service
class ProfileService(
    private val db: UserDatabase,
    private val repository: ProfileRepository,
) {
    fun ofCaller(token: UserToken): Profile = db.asUser(token) { sql ->
        repository.findCaller(sql) ?: throw NotFoundException("Seu login não tem um perfil no app.")
    }
}
