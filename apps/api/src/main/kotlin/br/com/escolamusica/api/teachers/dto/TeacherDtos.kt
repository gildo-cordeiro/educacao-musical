package br.com.escolamusica.api.teachers.dto

import br.com.escolamusica.api.teachers.SaveTeacher
import br.com.escolamusica.api.teachers.TeacherDetails
import jakarta.validation.constraints.DecimalMax
import jakarta.validation.constraints.DecimalMin
import jakarta.validation.constraints.NotBlank
import jakarta.validation.constraints.Size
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
    val loginEmail: String?,
    val invitePending: Boolean,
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
    loginEmail = row.loginEmail,
    invitePending = row.invitePending,
    instruments = instruments.map { TeacherInstrumentResponse(it.id, it.name) },
)

data class TeacherIdResponse(val id: Long)

data class SaveTeacherRequest(
    @field:NotBlank(message = "Informe o nome do professor.")
    @field:Size(max = 200, message = "O nome do professor pode ter no máximo 200 letras.")
    val name: String = "",
    @field:Size(max = 40, message = "O telefone do professor é longo demais.")
    val phone: String? = null,
    @field:Size(max = 200, message = "A chave Pix é longa demais.")
    val pixKey: String? = null,
    @field:DecimalMin(value = "0", message = "O percentual do repasse vai de 0 a 100.")
    @field:DecimalMax(value = "100", message = "O percentual do repasse vai de 0 a 100.")
    val payoutPercentage: BigDecimal = BigDecimal(50),
    val active: Boolean = true,
    val instrumentIds: List<Long> = emptyList(),
) {
    fun toCommand() = SaveTeacher(
        name = name.trim(),
        phone = phone?.trim()?.takeIf { it.isNotEmpty() },
        pixKey = pixKey?.trim()?.takeIf { it.isNotEmpty() },
        payoutPercentage = payoutPercentage,
        active = active,
        instrumentIds = instrumentIds.distinct(),
    )
}
