package br.com.escolamusica.api.teachers

import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.teachers.dto.SaveTeacherRequest
import br.com.escolamusica.api.teachers.dto.TeacherIdResponse
import br.com.escolamusica.api.teachers.dto.TeacherListResponse
import br.com.escolamusica.api.teachers.dto.toResponse
import jakarta.validation.Valid
import org.springframework.http.HttpStatus
import org.springframework.web.bind.annotation.DeleteMapping
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PathVariable
import org.springframework.web.bind.annotation.PostMapping
import org.springframework.web.bind.annotation.PutMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.ResponseStatus
import org.springframework.web.bind.annotation.RestController

@RestController
class TeacherController(private val teachers: TeacherService) {

    @GetMapping("/teachers")
    fun list(token: UserToken) = TeacherListResponse(teachers.list(token).map { it.toResponse() })

    @PostMapping("/teachers")
    @ResponseStatus(HttpStatus.CREATED)
    fun create(token: UserToken, @Valid @RequestBody request: SaveTeacherRequest) =
        TeacherIdResponse(teachers.create(token, request.toCommand()))

    @PutMapping("/teachers/{id}")
    fun update(token: UserToken, @PathVariable id: Long, @Valid @RequestBody request: SaveTeacherRequest) =
        TeacherIdResponse(teachers.update(token, id, request.toCommand()))

    @DeleteMapping("/teachers/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    fun delete(token: UserToken, @PathVariable id: Long) {
        teachers.delete(token, id)
    }
}
