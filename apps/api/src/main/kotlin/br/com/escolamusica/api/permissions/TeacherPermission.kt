package br.com.escolamusica.api.permissions

import br.com.escolamusica.api.shared.security.Permission

data class TeacherPermission(val permission: Permission, val enabled: Boolean)
