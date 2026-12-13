package br.com.escolamusica.api.teachers

import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.teachers.dto.TeacherInviteRequest
import br.com.escolamusica.api.teachers.dto.TeacherInviteResponse
import br.com.escolamusica.api.teachers.dto.toResponse
import jakarta.validation.Valid
import org.springframework.web.bind.annotation.PathVariable
import org.springframework.web.bind.annotation.PostMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.RestController

@RestController
class TeacherInviteController(private val invites: TeacherInviteService) {

    @PostMapping("/teachers/{id}/invite")
    fun invite(token: UserToken, @PathVariable id: Long, @Valid @RequestBody request: TeacherInviteRequest): TeacherInviteResponse =
        invites.invite(token, id, request.email, request.reset).toResponse()
}
