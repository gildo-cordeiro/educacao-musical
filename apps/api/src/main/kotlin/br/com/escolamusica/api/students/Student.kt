package br.com.escolamusica.api.students

import java.time.LocalDate
import java.time.LocalTime

data class Guardian(val id: Long, val name: String, val phone: String?, val cpf: String?)

data class Student(
    val id: Long,
    val name: String,
    val birthDate: LocalDate?,
    val phone: String?,
    val instagram: String?,
    val specialNeeds: String?,
    val active: Boolean,
    val guardian: Guardian?,
)

data class SaveGuardian(val name: String, val phone: String?, val cpf: String?)

data class SaveStudent(
    val name: String,
    val birthDate: LocalDate?,
    val phone: String?,
    val instagram: String?,
    val specialNeeds: String?,
    val active: Boolean,
    val guardian: SaveGuardian?,
)

data class StudentLesson(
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
