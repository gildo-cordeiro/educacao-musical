package br.com.escolamusica.api.shared.security

import org.springframework.security.oauth2.jwt.Jwt
import java.util.Base64
import java.util.UUID

class UserToken(val userId: UUID, val claimsJson: String, val requestedRole: Role? = null) {

    override fun toString() = "UserToken(userId=$userId, requestedRole=$requestedRole)"

    companion object {
        const val ROLE_HEADER = "X-Role"

        fun from(jwt: Jwt, requestedRole: Role? = null) = UserToken(
            userId = UUID.fromString(jwt.subject),
            claimsJson = String(Base64.getUrlDecoder().decode(jwt.tokenValue.split('.')[1])),
            requestedRole = requestedRole,
        )
    }
}
