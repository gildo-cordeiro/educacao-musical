package br.com.escolamusica.api.home

import br.com.escolamusica.api.home.dto.toResponse
import br.com.escolamusica.api.shared.security.UserToken
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.RestController

@RestController
class HomeController(private val home: HomeService) {

    @GetMapping("/home")
    fun summary(token: UserToken) = home.summary(token).toResponse()
}
