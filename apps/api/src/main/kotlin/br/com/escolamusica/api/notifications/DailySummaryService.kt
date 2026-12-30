package br.com.escolamusica.api.notifications

import br.com.escolamusica.api.invoices.InvoiceService
import br.com.escolamusica.api.lessons.LessonService
import br.com.escolamusica.api.shared.time.TimeConfig
import br.com.escolamusica.api.notifications.webpush.PushGateway
import br.com.escolamusica.api.notifications.webpush.PushResult
import br.com.escolamusica.api.notifications.webpush.PushTarget
import br.com.escolamusica.api.shared.database.ServiceDatabase
import com.fasterxml.jackson.databind.ObjectMapper
import org.slf4j.LoggerFactory
import org.springframework.stereotype.Service
import java.time.Clock
import java.time.LocalDate
import java.time.YearMonth

data class DailySummaryResult(val sent: Int, val removed: Int)

private class Message(val title: String, val body: String, val targets: List<PushTarget>)

@Service
class DailySummaryService(
    private val service: ServiceDatabase,
    private val repository: NotificationRepository,
    private val notifications: NotificationService,
    private val invoices: InvoiceService,
    private val lessons: LessonService,
    private val gateway: PushGateway,
    private val mapper: ObjectMapper,
    private val clock: Clock,
) {
    private val log = LoggerFactory.getLogger(DailySummaryService::class.java)

    fun run(): DailySummaryResult {
        val today = LocalDate.now(clock)
        runCatching { invoices.generateForAllSchools(YearMonth.from(today)) }
            .onFailure { log.error("Could not create the month's invoices", it) }
        val schools = service.run { repository.schoolsToSummarize(it, today) }
        if (schools.isEmpty()) return DailySummaryResult(0, 0)

        val keys = notifications.keys()
        var sent = 0
        var removed = 0
        for (school in schools) {
            val messages = claim(school, today)
            val gone = mutableListOf<Long>()
            for (message in messages) {
                val payload = mapper.writeValueAsBytes(mapOf("title" to message.title, "body" to message.body))
                for (target in message.targets) {
                    when (gateway.send(target, payload, keys)) {
                        PushResult.SENT -> sent++
                        PushResult.GONE -> gone += target.id
                        PushResult.FAILED -> Unit
                    }
                }
            }
            service.run { repository.deleteSubscriptions(it, gone) }
            removed += gone.size
        }
        return DailySummaryResult(sent, removed)
    }

    private fun claim(school: Long, today: LocalDate): List<Message> {
        runCatching { lessons.generateForSchool(school, today, today) }
            .onFailure { log.error("Could not create today's lessons", it) }
        return service.run { sql ->
            val todayLessons = repository.lessonsToday(sql, school, today)
            val trials = repository.trialsToday(sql, school, today, TimeConfig.SCHOOL_ZONE)
            val ownerLines = lines(repository.moneySummary(sql, school, today)) + lessonLines(todayLessons.size, trials)
            val owner = repository.ownerSubscriptions(sql, school)
            val teachers = repository.teacherSubscriptions(sql, school).groupBy { it.teacherId }
            val messages = buildList {
                if (ownerLines.isNotEmpty() && owner.isNotEmpty()) add(Message(TITLE, ownerLines.joinToString("\n"), owner))
                for ((teacher, targets) in teachers) {
                    val mine = todayLessons.filter { it.teacherId == teacher }
                    val teacherLines = teacherLines(mine, trials.filter { it.teacherId == teacher })
                    if (teacherLines.isNotEmpty()) add(Message(TEACHER_TITLE, teacherLines.joinToString("\n"), targets.map { it.target }))
                }
            }
            if (messages.isEmpty() || !repository.markRun(sql, school, today)) emptyList() else messages
        }
    }

    private fun lessonLines(lessons: Int, trials: List<TrialToday>): List<String> = buildList {
        if (lessons > 0) add("Aulas hoje: $lessons")
        trials.take(MAX_TRIALS).forEach { add("Aula experimental: ${it.name} às ${it.time}") }
    }

    private fun teacherLines(lessons: List<LessonToday>, trials: List<TrialToday>): List<String> = buildList {
        lessons.firstOrNull()?.let { add("Aulas hoje: ${lessons.size}, a primeira às ${it.startTime} (${it.roomName})") }
        trials.take(MAX_TRIALS).forEach { add("Aula experimental: ${it.name} às ${it.time}") }
    }

    private fun lines(summary: MoneySummary): List<String> = buildList {
        with(summary.dueToday) {
            if (count > 0) add("Vencem hoje: $count ${if (count == 1) "mensalidade" else "mensalidades"} (${Brl.format(total)})")
        }
        with(summary.overdue) { if (count > 0) add("Atrasadas: $count (${Brl.format(total)})") }
        with(summary.payoutsToPay) { if (count > 0) add("Repasses a pagar: $count (${Brl.format(total)})") }
    }

    private companion object {
        const val TITLE = "Resumo do dia"
        const val TEACHER_TITLE = "Suas aulas de hoje"
        const val MAX_TRIALS = 3
    }
}
