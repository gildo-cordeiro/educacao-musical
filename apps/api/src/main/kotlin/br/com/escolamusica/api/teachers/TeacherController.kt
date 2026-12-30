package br.com.escolamusica.api.teachers

import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.teachers.dto.TeacherListResponse
import br.com.escolamusica.api.teachers.dto.toResponse
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.RestController

@RestController
class TeacherController(private val teachers: TeacherService) {

    @GetMapping("/teachers")
    fun list(token: UserToken) = TeacherListResponse(teachers.list(token).map { it.toResponse() })
}
