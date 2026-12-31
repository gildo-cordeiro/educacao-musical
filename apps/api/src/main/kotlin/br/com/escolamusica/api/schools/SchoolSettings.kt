package br.com.escolamusica.api.schools

import java.math.BigDecimal

data class SchoolSettings(
    val id: Long,
    val name: String,
    val cnpj: String?,
    val city: String?,
    val phone: String?,
    val pixKey: String?,
    val defaultPayoutPercentage: BigDecimal,
    val accentColor: String?,
)

data class SchoolProfile(val name: String, val city: String?, val phone: String?, val accentColor: String?)
