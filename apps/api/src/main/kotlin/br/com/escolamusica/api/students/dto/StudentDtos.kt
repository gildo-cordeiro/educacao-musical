package br.com.escolamusica.api.students.dto

import br.com.escolamusica.api.students.SaveGuardian
import br.com.escolamusica.api.students.SaveStudent
import br.com.escolamusica.api.students.Student
import br.com.escolamusica.api.students.StudentLesson
import jakarta.validation.Valid
import jakarta.validation.constraints.NotBlank
import jakarta.validation.constraints.Size
import java.time.LocalDate
import java.time.LocalTime

data class GuardianRequest(
    @field:NotBlank(message = "Informe o nome do responsável.")
    @field:Size(max = 200, message = "O nome do responsável pode ter no máximo 200 letras.")
    val name: String = "",
    @field:Size(max = 40, message = "O telefone do responsável é longo demais.")
    val phone: String? = null,
    @field:Size(max = 20, message = "O CPF do responsável é longo demais.")
    val cpf: String? = null,
)

data class SaveStudentRequest(
    @field:NotBlank(message = "Informe o nome do aluno.")
    @field:Size(max = 200, message = "O nome do aluno pode ter no máximo 200 letras.")
    val name: String = "",
    val birthDate: LocalDate? = null,
    @field:Size(max = 40, message = "O telefone do aluno é longo demais.")
    val phone: String? = null,
    @field:Size(max = 100, message = "O Instagram do aluno é longo demais.")
    val instagram: String? = null,
    @field:Size(max = 2000, message = "As necessidades especiais podem ter no máximo 2000 letras.")
    val specialNeeds: String? = null,
    val active: Boolean = true,
    @field:Valid
    val guardian: GuardianRequest? = null,
) {
    fun toCommand() = SaveStudent(
        name = name.trim(),
        birthDate = birthDate,
        phone = phone.blankToNull(),
        instagram = instagram.blankToNull(),
        specialNeeds = specialNeeds.blankToNull(),
        active = active,
        guardian = guardian?.let { SaveGuardian(it.name.trim(), it.phone.blankToNull(), it.cpf.blankToNull()) },
    )
}

private fun String?.blankToNull(): String? = this?.trim()?.takeIf { it.isNotEmpty() }

data class GuardianResponse(val id: Long, val name: String, val phone: String?, val cpf: String?)

data class StudentResponse(
    val id: Long,
    val name: String,
    val birthDate: LocalDate?,
    val phone: String?,
    val instagram: String?,
    val specialNeeds: String?,
    val active: Boolean,
    val guardian: GuardianResponse?,
)

data class StudentListResponse(val students: List<StudentResponse>)

data class StudentIdResponse(val id: Long)

fun Student.toResponse() = StudentResponse(
    id = id,
    name = name,
    birthDate = birthDate,
    phone = phone,
    instagram = instagram,
    specialNeeds = specialNeeds,
    active = active,
    guardian = guardian?.let { GuardianResponse(it.id, it.name, it.phone, it.cpf) },
)

data class StudentLessonResponse(
    val lessonId: Long,
    val date: LocalDate,
    val startTime: LocalTime,
    val lessonStatus: String,
    val report: String?,
    val teacherName: String,
    val attendance: String?,
    val note: String?,
    val makeup: Boolean,
)

data class StudentLessonListResponse(val lessons: List<StudentLessonResponse>)

fun StudentLesson.toResponse() = StudentLessonResponse(lessonId, date, startTime, lessonStatus, report, teacherName, attendance, note, makeup)
