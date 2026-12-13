package br.com.escolamusica.api.profiles

import br.com.escolamusica.api.profiles.dto.ProfileResponse
import br.com.escolamusica.api.profiles.dto.toResponse
import br.com.escolamusica.api.shared.security.UserToken
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.RestController

@RestController
class ProfileController(private val profiles: ProfileService) {

    @GetMapping("/me")
    fun me(token: UserToken): ProfileResponse = profiles.me(token).toResponse()
}
