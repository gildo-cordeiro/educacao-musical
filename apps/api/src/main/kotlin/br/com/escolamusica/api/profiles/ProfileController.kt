package br.com.escolamusica.api.profiles

import br.com.escolamusica.api.profiles.dto.ProfileResponse
import br.com.escolamusica.api.profiles.dto.RenameRequest
import br.com.escolamusica.api.profiles.dto.toResponse
import br.com.escolamusica.api.shared.security.UserToken
import jakarta.validation.Valid
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PutMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.RestController

@RestController
class ProfileController(private val profiles: ProfileService) {

    @GetMapping("/profile", "/me")
    fun profile(token: UserToken): ProfileResponse = profiles.ofCaller(token).toResponse()

    @PutMapping("/profile/name")
    fun rename(token: UserToken, @Valid @RequestBody request: RenameRequest): ProfileResponse =
        profiles.rename(token, request.name.trim()).toResponse()
}
