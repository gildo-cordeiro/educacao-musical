package br.com.escolamusica.api

import org.springframework.http.ResponseEntity
import org.springframework.security.core.annotation.AuthenticationPrincipal
import org.springframework.security.oauth2.jwt.Jwt
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.RestController
import java.util.UUID

data class Profile(val id: UUID, val name: String, val role: String)

/** The signed-in user's profile, read through RLS: the smallest end-to-end check of token, connection and role. */
@RestController
class MeController(private val db: UserDatabase) {

    @GetMapping("/me")
    fun me(@AuthenticationPrincipal jwt: Jwt): ResponseEntity<Profile> {
        val profile = db.asUser(jwt) { sql ->
            sql.sql("select id, name, role::text as role from profiles where id = auth.uid()")
                .query(Profile::class.java)
                .optional()
        }
        return profile.map { ResponseEntity.ok(it) }.orElse(ResponseEntity.notFound().build())
    }
}
