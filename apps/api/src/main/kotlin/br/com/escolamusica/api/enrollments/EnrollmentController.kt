package br.com.escolamusica.api.enrollments

import br.com.escolamusica.api.enrollments.dto.EnrollmentIdResponse
import br.com.escolamusica.api.enrollments.dto.SaveEnrollmentRequest
import br.com.escolamusica.api.shared.security.UserToken
import jakarta.validation.Valid
import org.springframework.http.HttpStatus
import org.springframework.web.bind.annotation.PathVariable
import org.springframework.web.bind.annotation.PostMapping
import org.springframework.web.bind.annotation.PutMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.ResponseStatus
import org.springframework.web.bind.annotation.RestController

@RestController
class EnrollmentController(private val enrollments: EnrollmentService) {

    @PostMapping("/enrollments")
    @ResponseStatus(HttpStatus.CREATED)
    fun create(token: UserToken, @Valid @RequestBody request: SaveEnrollmentRequest) =
        EnrollmentIdResponse(enrollments.save(token, null, request.toCommand()))

    @PutMapping("/enrollments/{id}")
    fun update(token: UserToken, @PathVariable id: Long, @Valid @RequestBody request: SaveEnrollmentRequest) =
        EnrollmentIdResponse(enrollments.save(token, id, request.toCommand()))
}
