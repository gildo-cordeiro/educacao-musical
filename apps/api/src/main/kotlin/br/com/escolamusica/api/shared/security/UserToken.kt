package br.com.escolamusica.api.shared.security

import org.springframework.security.oauth2.jwt.Jwt
import java.util.Base64
import java.util.UUID

class UserToken(val userId: UUID, val claimsJson: String) {

    override fun toString() = "UserToken(userId=$userId)"

    companion object {
        fun from(jwt: Jwt) = UserToken(
            userId = UUID.fromString(jwt.subject),
            claimsJson = String(Base64.getUrlDecoder().decode(jwt.tokenValue.split('.')[1])),
        )
    }
}
