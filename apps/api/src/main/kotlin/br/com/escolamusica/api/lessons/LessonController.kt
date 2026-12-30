package br.com.escolamusica.api.lessons

import br.com.escolamusica.api.lessons.dto.HolidayRequest
import br.com.escolamusica.api.lessons.dto.LessonIdResponse
import br.com.escolamusica.api.lessons.dto.LessonStatusRequest
import br.com.escolamusica.api.lessons.dto.LessonsGeneratedResponse
import br.com.escolamusica.api.lessons.dto.MakeupRequest
import br.com.escolamusica.api.lessons.dto.MoveRequest
import br.com.escolamusica.api.lessons.dto.SaveLessonRecordRequest
import br.com.escolamusica.api.lessons.dto.toResponse
import br.com.escolamusica.api.shared.security.UserToken
import jakarta.validation.Valid
import org.springframework.format.annotation.DateTimeFormat
import org.springframework.http.HttpStatus
import org.springframework.web.bind.annotation.DeleteMapping
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PathVariable
import org.springframework.web.bind.annotation.PostMapping
import org.springframework.web.bind.annotation.PutMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.RequestParam
import org.springframework.web.bind.annotation.ResponseStatus
import org.springframework.web.bind.annotation.RestController
import java.time.LocalDate

@RestController
class LessonController(private val lessons: LessonService) {

    @PostMapping("/lessons/generate")
    fun generate(
        token: UserToken,
        @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) date: LocalDate,
    ) = LessonsGeneratedResponse(lessons.generate(token, date))

    @GetMapping("/lessons")
    fun list(
        token: UserToken,
        @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) from: LocalDate,
        @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) to: LocalDate,
    ) = lessons.listPeriod(token, from, to).toResponse()

    @PutMapping("/lessons/{id}/record")
    fun saveRecord(token: UserToken, @PathVariable id: Long, @Valid @RequestBody request: SaveLessonRecordRequest) =
        LessonIdResponse(lessons.saveRecord(token, id, request.report, request.toMarks()))

    @PutMapping("/lessons/{id}/status")
    fun setStatus(token: UserToken, @PathVariable id: Long, @RequestBody request: LessonStatusRequest) =
        LessonIdResponse(lessons.setCancelled(token, id, request.cancelled))

    @PostMapping("/lessons/{id}/makeup")
    @ResponseStatus(HttpStatus.CREATED)
    fun scheduleMakeup(token: UserToken, @PathVariable id: Long, @Valid @RequestBody request: MakeupRequest) =
        LessonIdResponse(lessons.scheduleMakeup(token, id, request.toCommand()))

    @DeleteMapping("/lessons/{id}/makeup/{studentId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    fun unscheduleMakeup(token: UserToken, @PathVariable id: Long, @PathVariable studentId: Long) {
        lessons.unscheduleMakeup(token, id, studentId)
    }

    @PostMapping("/lessons/{id}/move")
    fun move(token: UserToken, @PathVariable id: Long, @Valid @RequestBody request: MoveRequest) =
        LessonIdResponse(lessons.move(token, id, request.toCommand()))

    @DeleteMapping("/lessons/{id}/move")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    fun undoMove(token: UserToken, @PathVariable id: Long) {
        lessons.undoMove(token, id)
    }

    @PutMapping("/holidays/{date}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    fun saveHoliday(
        token: UserToken,
        @PathVariable @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) date: LocalDate,
        @Valid @RequestBody request: HolidayRequest,
    ) {
        lessons.saveHoliday(token, date, request.name)
    }

    @DeleteMapping("/holidays/{date}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    fun deleteHoliday(token: UserToken, @PathVariable @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) date: LocalDate) {
        lessons.deleteHoliday(token, date)
    }
}
