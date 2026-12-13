package br.com.escolamusica.api

import org.springframework.http.ResponseEntity
import org.springframework.security.core.annotation.AuthenticationPrincipal
import org.springframework.security.oauth2.jwt.Jwt
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.RestController
import java.util.UUID

data class Profile(val id: UUID, val name: String, val role: String, val schoolId: Long?, val schoolName: String?)

@RestController
class MeController(private val db: UserDatabase) {

    @GetMapping("/me")
    fun me(@AuthenticationPrincipal jwt: Jwt): ResponseEntity<Profile> {
        val profile = db.asUser(jwt) { sql ->
            sql.sql(
                """
                select p.id, p.name, p.role::text as role, s.id as school_id, s.name as school_name
                  from profiles p left join schools s on s.id = current_school_id()
                 where p.id = auth.uid()
                """,
            )
                .query(Profile::class.java)
                .optional()
        }
        return profile.map { ResponseEntity.ok(it) }.orElse(ResponseEntity.notFound().build())
    }
}
