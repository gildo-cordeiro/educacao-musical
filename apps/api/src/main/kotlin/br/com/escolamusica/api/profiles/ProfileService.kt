package br.com.escolamusica.api.profiles

import br.com.escolamusica.api.UserDatabase
import org.springframework.security.oauth2.jwt.Jwt
import org.springframework.stereotype.Service

@Service
class ProfileService(
    private val db: UserDatabase,
    private val repository: ProfileRepository,
) {
    fun me(jwt: Jwt): Profile? = db.asUser(jwt) { sql -> repository.findCaller(sql) }
}
