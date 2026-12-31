package br.com.escolamusica.api.schools.dto

import br.com.escolamusica.api.schools.NewSchool
import br.com.escolamusica.api.schools.SchoolProfile
import br.com.escolamusica.api.schools.SchoolSettings
import jakarta.validation.constraints.DecimalMax
import jakarta.validation.constraints.DecimalMin
import jakarta.validation.constraints.NotBlank
import jakarta.validation.constraints.NotNull
import jakarta.validation.constraints.Pattern
import jakarta.validation.constraints.Size
import java.math.BigDecimal

class CreateSchoolRequest(
    name: String = "",
    cnpj: String = "",
) {
    @field:NotBlank(message = "Informe o nome da escola.")
    @field:Size(max = 120, message = "O nome da escola pode ter até 120 letras.")
    val name: String = name.trim()

    @field:NotBlank(message = "Informe o CNPJ da escola.")
    val cnpj: String = cnpj
}

data class SchoolResponse(val id: Long, val name: String, val cnpj: String)

fun NewSchool.toResponse() = SchoolResponse(id, name, cnpj)

class SchoolSettingsRequest(
    name: String = "",
    cnpj: String = "",
    city: String? = null,
    phone: String? = null,
    pixKey: String? = null,
    accentColor: String? = null,
    @field:NotNull(message = "Informe o percentual de repasse padrão.")
    @field:DecimalMin(value = "0", message = "O repasse padrão deve ficar entre 0 e 100.")
    @field:DecimalMax(value = "100", message = "O repasse padrão deve ficar entre 0 e 100.")
    val defaultPayoutPercentage: BigDecimal? = null,
) {
    @field:NotBlank(message = "Informe o nome da escola.")
    @field:Size(max = 120, message = "O nome da escola pode ter até 120 letras.")
    val name: String = name.trim()

    @field:NotBlank(message = "Informe o CNPJ da escola.")
    val cnpj: String = cnpj.trim()

    @field:Size(max = 80, message = "A cidade pode ter até 80 letras.")
    val city: String? = city?.trim()?.ifEmpty { null }

    @field:Pattern(regexp = "^\\d{10,11}$", message = "Informe o telefone com DDD, só números.")
    val phone: String? = phone?.trim()?.ifEmpty { null }

    @field:Size(max = 140, message = "A chave Pix pode ter até 140 caracteres.")
    val pixKey: String? = pixKey?.trim()?.ifEmpty { null }

    @field:Pattern(regexp = "^#[0-9A-F]{6}$", message = "Informe a cor no formato #RRGGBB.")
    val accentColor: String? = accentColor?.trim()?.uppercase()?.ifEmpty { null }

    fun toSettings() = SchoolSettings(0, name, cnpj, city, phone, pixKey, defaultPayoutPercentage ?: BigDecimal.ZERO, accentColor)
}

class SchoolProfileRequest(
    name: String = "",
    city: String? = null,
    phone: String? = null,
    accentColor: String? = null,
) {
    @field:NotBlank(message = "Informe o nome da escola.")
    @field:Size(max = 120, message = "O nome da escola pode ter até 120 letras.")
    val name: String = name.trim()

    @field:Size(max = 80, message = "A cidade pode ter até 80 letras.")
    val city: String? = city?.trim()?.ifEmpty { null }

    @field:Pattern(regexp = "^\\d{10,11}$", message = "Informe o telefone com DDD, só números.")
    val phone: String? = phone?.trim()?.ifEmpty { null }

    @field:Pattern(regexp = "^#[0-9A-F]{6}$", message = "Informe a cor no formato #RRGGBB.")
    val accentColor: String? = accentColor?.trim()?.uppercase()?.ifEmpty { null }

    fun toProfile() = SchoolProfile(name, city, phone, accentColor)
}

data class SchoolSettingsResponse(
    val id: Long,
    val name: String,
    val cnpj: String?,
    val city: String?,
    val phone: String?,
    val pixKey: String?,
    val defaultPayoutPercentage: BigDecimal,
    val accentColor: String?,
)

fun SchoolSettings.toSettingsResponse() = SchoolSettingsResponse(id, name, cnpj, city, phone, pixKey, defaultPayoutPercentage, accentColor)
