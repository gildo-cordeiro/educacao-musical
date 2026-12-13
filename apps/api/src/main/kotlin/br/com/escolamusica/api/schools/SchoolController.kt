package br.com.escolamusica.api.schools

import br.com.escolamusica.api.schools.dto.CreateSchoolRequest
import br.com.escolamusica.api.schools.dto.SchoolSettingsRequest
import br.com.escolamusica.api.schools.dto.SchoolSettingsResponse
import br.com.escolamusica.api.schools.dto.SchoolResponse
import br.com.escolamusica.api.schools.dto.toResponse
import br.com.escolamusica.api.schools.dto.toSettingsResponse
import br.com.escolamusica.api.shared.security.UserToken
import jakarta.validation.Valid
import org.springframework.http.HttpStatus
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PostMapping
import org.springframework.web.bind.annotation.PutMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.ResponseStatus
import org.springframework.web.bind.annotation.RestController

@RestController
class SchoolController(private val schools: SchoolService) {

    @PostMapping("/schools")
    @ResponseStatus(HttpStatus.CREATED)
    fun create(token: UserToken, @Valid @RequestBody request: CreateSchoolRequest): SchoolResponse =
        schools.create(token, request.name, request.cnpj).toResponse()

    @GetMapping("/school")
    fun settings(token: UserToken): SchoolSettingsResponse = schools.settings(token).toSettingsResponse()

    @PutMapping("/school")
    fun update(token: UserToken, @Valid @RequestBody request: SchoolSettingsRequest): SchoolSettingsResponse =
        schools.update(token, request.toSettings()).toSettingsResponse()
}
