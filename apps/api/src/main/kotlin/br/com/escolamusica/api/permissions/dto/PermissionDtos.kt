package br.com.escolamusica.api.permissions.dto

import br.com.escolamusica.api.permissions.TeacherPermission

data class SetPermissionRequest(val enabled: Boolean = false)

data class TeacherPermissionResponse(val key: String, val group: String, val enabled: Boolean, val available: Boolean)

data class TeacherPermissionsResponse(val permissions: List<TeacherPermissionResponse>)

fun List<TeacherPermission>.toResponse() = TeacherPermissionsResponse(
    map { TeacherPermissionResponse(it.permission.key, it.permission.group, it.enabled, it.permission.available) },
)
