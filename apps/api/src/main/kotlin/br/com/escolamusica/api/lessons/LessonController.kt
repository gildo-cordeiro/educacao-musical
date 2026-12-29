package br.com.escolamusica.api.lessons

import br.com.escolamusica.api.lessons.dto.LessonsGeneratedResponse
import br.com.escolamusica.api.shared.security.UserToken
import org.springframework.format.annotation.DateTimeFormat
import org.springframework.web.bind.annotation.PostMapping
import org.springframework.web.bind.annotation.RequestParam
import org.springframework.web.bind.annotation.RestController
import java.time.LocalDate

@RestController
class LessonController(private val lessons: LessonService) {

    @PostMapping("/lessons/generate")
    fun generate(
        token: UserToken,
        @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) date: LocalDate,
    ) = LessonsGeneratedResponse(lessons.generate(token, date))
}
