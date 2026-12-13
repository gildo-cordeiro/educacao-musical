package br.com.escolamusica.api.schools.dto

import br.com.escolamusica.api.schools.NewSchool
import jakarta.validation.constraints.NotBlank
import jakarta.validation.constraints.Size

data class CreateSchoolRequest(
    @field:NotBlank(message = "Informe o nome da escola.")
    @field:Size(max = 120, message = "O nome da escola pode ter até 120 letras.")
    val name: String = "",
    @field:NotBlank(message = "Informe o CNPJ da escola.")
    val taxId: String = "",
)

data class SchoolResponse(val id: Long, val name: String, val taxId: String)

fun NewSchool.toResponse() = SchoolResponse(id, name, taxId)
