package br.com.escolamusica.api.schools

import br.com.escolamusica.api.schools.dto.CreateSchoolRequest
import br.com.escolamusica.api.schools.dto.SchoolResponse
import br.com.escolamusica.api.schools.dto.toResponse
import br.com.escolamusica.api.shared.security.UserToken
import jakarta.validation.Valid
import org.springframework.http.HttpStatus
import org.springframework.web.bind.annotation.PostMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.ResponseStatus
import org.springframework.web.bind.annotation.RestController

@RestController
class SchoolController(private val schools: SchoolService) {

    @PostMapping("/schools")
    @ResponseStatus(HttpStatus.CREATED)
    fun create(token: UserToken, @Valid @RequestBody request: CreateSchoolRequest): SchoolResponse =
        schools.create(token, request.name, request.taxId).toResponse()
}
