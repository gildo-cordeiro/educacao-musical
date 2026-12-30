package br.com.escolamusica.api.students

import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.students.dto.SaveStudentRequest
import br.com.escolamusica.api.students.dto.StudentIdResponse
import br.com.escolamusica.api.students.dto.StudentLessonListResponse
import br.com.escolamusica.api.students.dto.StudentListResponse
import br.com.escolamusica.api.students.dto.toResponse
import jakarta.validation.Valid
import org.springframework.http.HttpStatus
import org.springframework.web.bind.annotation.DeleteMapping
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PathVariable
import org.springframework.web.bind.annotation.PostMapping
import org.springframework.web.bind.annotation.PutMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.ResponseStatus
import org.springframework.web.bind.annotation.RestController

@RestController
class StudentController(private val students: StudentService) {

    @GetMapping("/students")
    fun list(token: UserToken) = StudentListResponse(students.list(token).map { it.toResponse() })

    @GetMapping("/students/{id}")
    fun get(token: UserToken, @PathVariable id: Long) = students.get(token, id).toResponse()

    @GetMapping("/students/{id}/lessons")
    fun lessons(token: UserToken, @PathVariable id: Long) = StudentLessonListResponse(students.lessonsOf(token, id).map { it.toResponse() })

    @PostMapping("/students")
    @ResponseStatus(HttpStatus.CREATED)
    fun create(token: UserToken, @Valid @RequestBody request: SaveStudentRequest) =
        StudentIdResponse(students.create(token, request.toCommand()))

    @PutMapping("/students/{id}")
    fun update(token: UserToken, @PathVariable id: Long, @Valid @RequestBody request: SaveStudentRequest) =
        StudentIdResponse(students.update(token, id, request.toCommand()))

    @DeleteMapping("/students/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    fun delete(token: UserToken, @PathVariable id: Long) {
        students.delete(token, id)
    }
}
