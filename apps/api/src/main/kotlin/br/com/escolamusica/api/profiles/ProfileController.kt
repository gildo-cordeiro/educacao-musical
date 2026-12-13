package br.com.escolamusica.api.profiles

import org.springframework.http.ResponseEntity
import org.springframework.security.core.annotation.AuthenticationPrincipal
import org.springframework.security.oauth2.jwt.Jwt
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.RestController

@RestController
class ProfileController(private val profiles: ProfileService) {

    @GetMapping("/me")
    fun me(@AuthenticationPrincipal jwt: Jwt): ResponseEntity<Profile> =
        profiles.me(jwt)?.let { ResponseEntity.ok(it) } ?: ResponseEntity.notFound().build()
}
