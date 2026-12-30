package br.com.escolamusica.api.teachers.dto

import br.com.escolamusica.api.teachers.TeacherDetails
import java.math.BigDecimal

data class TeacherInstrumentResponse(val id: Long, val name: String)

data class TeacherResponse(
    val id: Long,
    val name: String,
    val phone: String?,
    val pixKey: String?,
    val payoutPercentage: BigDecimal,
    val active: Boolean,
    val hasLogin: Boolean,
    val instruments: List<TeacherInstrumentResponse>,
)

data class TeacherListResponse(val teachers: List<TeacherResponse>)

fun TeacherDetails.toResponse() = TeacherResponse(
    id = row.id,
    name = row.name,
    phone = row.phone,
    pixKey = row.pixKey,
    payoutPercentage = row.payoutPercentage,
    active = row.active,
    hasLogin = row.hasLogin,
    instruments = instruments.map { TeacherInstrumentResponse(it.id, it.name) },
)
