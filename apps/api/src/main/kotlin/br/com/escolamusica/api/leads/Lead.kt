package br.com.escolamusica.api.leads

import java.time.OffsetDateTime

data class LeadRecord(
    val id: Long,
    val name: String,
    val phone: String?,
    val instrumentId: Long?,
    val instrumentName: String?,
    val teacherId: Long?,
    val teacherName: String?,
    val trialClassAt: OffsetDateTime?,
    val status: String,
    val studentId: Long?,
)

data class SaveLead(
    val name: String,
    val phone: String?,
    val instrumentId: Long?,
    val teacherId: Long?,
    val trialClassAt: OffsetDateTime,
    val status: String?,
)
