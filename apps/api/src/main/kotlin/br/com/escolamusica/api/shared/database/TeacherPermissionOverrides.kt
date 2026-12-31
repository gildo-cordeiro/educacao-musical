package br.com.escolamusica.api.shared.database

import br.com.escolamusica.api.shared.security.Permission

fun SqlSession.teacherPermissionOverrides(schoolId: Long): Map<Permission, Boolean> =
    sql("select permission, enabled from teacher_permissions where school_id = :school")
        .param("school", schoolId)
        .query { rs, _ -> Permission.parse(rs.getString("permission")) to rs.getBoolean("enabled") }
        .list()
        .mapNotNull { (permission, enabled) -> permission?.let { it to enabled } }
        .toMap()
