package br.com.escolamusica.api.teachers

import java.util.UUID

data class TeacherToInvite(val name: String, val loginId: UUID?, val schoolId: Long)

data class TeacherInvite(val code: String?, val phoneChanged: Boolean = false)
