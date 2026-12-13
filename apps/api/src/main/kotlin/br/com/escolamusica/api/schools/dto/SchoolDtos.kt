package br.com.escolamusica.api.schools.dto

import br.com.escolamusica.api.schools.NewSchool
import jakarta.validation.constraints.NotBlank
import jakarta.validation.constraints.Size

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
