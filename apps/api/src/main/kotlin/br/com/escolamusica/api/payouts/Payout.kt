package br.com.escolamusica.api.payouts

import java.math.BigDecimal
import java.time.LocalDate

data class Payout(
    val id: Long,
    val amount: BigDecimal,
    val paid: Boolean,
    val paidOn: LocalDate?,
    val teacherId: Long,
    val teacherName: String,
    val teacherPixKey: String?,
    val referenceMonth: LocalDate,
    val studentName: String,
    val instrumentName: String,
)
