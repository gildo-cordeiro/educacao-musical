package br.com.escolamusica.api.permissions

import br.com.escolamusica.api.permissions.dto.SetPermissionRequest
import br.com.escolamusica.api.permissions.dto.TeacherPermissionsResponse
import br.com.escolamusica.api.permissions.dto.toResponse
import br.com.escolamusica.api.shared.security.UserToken
import jakarta.validation.Valid
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PathVariable
import org.springframework.web.bind.annotation.PutMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.RestController

@RestController
class PermissionController(private val permissions: PermissionService) {

    @GetMapping("/permissions/teachers")
    fun ofTeachers(token: UserToken): TeacherPermissionsResponse = permissions.ofTeachers(token).toResponse()

    @PutMapping("/permissions/teachers/{key}")
    fun set(token: UserToken, @PathVariable key: String, @Valid @RequestBody request: SetPermissionRequest): TeacherPermissionsResponse =
        permissions.set(token, key, request.enabled).toResponse()
}
