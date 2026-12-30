package br.com.escolamusica.api.leads.dto

import br.com.escolamusica.api.leads.LeadRecord
import br.com.escolamusica.api.leads.SaveLead
import br.com.escolamusica.api.shared.web.BadRequestException
import jakarta.validation.constraints.NotBlank
import jakarta.validation.constraints.NotNull
import jakarta.validation.constraints.Pattern
import jakarta.validation.constraints.Positive
import jakarta.validation.constraints.Size
import java.time.OffsetDateTime

data class LeadIdResponse(val id: Long)

data class LeadResponse(
    val id: Long,
    val name: String,
    val phone: String?,
    val instrumentId: Long?,
    val instrumentName: String?,
    val teacherId: Long?,
    val teacherName: String?,
    val trialClassAt: String?,
    val status: String,
    val studentId: Long?,
)

data class LeadListResponse(val leads: List<LeadResponse>)

fun LeadRecord.toResponse() = LeadResponse(
    id, name, phone, instrumentId, instrumentName, teacherId, teacherName, trialClassAt?.toInstant()?.toString(), status, studentId,
)

data class SaveLeadRequest(
    @field:NotBlank(message = "Informe o nome do interessado.")
    @field:Size(max = 200, message = "O nome pode ter no máximo 200 letras.")
    val name: String = "",
    @field:Size(max = 40, message = "O telefone é longo demais.")
    val phone: String? = null,
    @field:Positive(message = "Instrumento inválido.")
    val instrumentId: Long? = null,
    @field:Positive(message = "Professor inválido.")
    val teacherId: Long? = null,
    @field:NotNull(message = "Informe o dia e a hora da aula experimental.")
    val trialClassAt: OffsetDateTime? = null,
    @field:Pattern(regexp = "scheduled|attended|dropped", message = "Escolha Agendada, Compareceu ou Desistiu.")
    val status: String? = null,
) {
    fun toCommand() = SaveLead(
        name = name.trim(),
        phone = phone?.trim()?.takeIf { it.isNotEmpty() },
        instrumentId = instrumentId,
        teacherId = teacherId,
        trialClassAt = trialClassAt ?: throw BadRequestException("Informe o dia e a hora da aula experimental."),
        status = status,
    )
}

data class LeadStatusRequest(
    @field:Pattern(regexp = "scheduled|attended|dropped", message = "Escolha Agendada, Compareceu ou Desistiu.")
    val status: String = "",
)

data class LeadStudentRequest(
    @field:Positive(message = "Escolha o aluno.")
    val studentId: Long = 0,
)
