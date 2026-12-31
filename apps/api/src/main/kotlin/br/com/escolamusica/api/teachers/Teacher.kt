package br.com.escolamusica.api.teachers

import java.math.BigDecimal

data class TeacherRow(
    val id: Long,
    val name: String,
    val phone: String?,
    val pixKey: String?,
    val payoutPercentage: BigDecimal,
    val active: Boolean,
    val hasLogin: Boolean,
    val loginEmail: String? = null,
    val invitePending: Boolean = false,
)

data class TeacherInstrument(val id: Long, val name: String)

data class TeacherDetails(val row: TeacherRow, val instruments: List<TeacherInstrument>)

data class SaveTeacher(
    val name: String,
    val phone: String?,
    val pixKey: String?,
    val payoutPercentage: BigDecimal,
    val active: Boolean,
    val instrumentIds: List<Long>,
)
