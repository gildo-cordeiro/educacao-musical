package br.com.escolamusica.api.home

import br.com.escolamusica.api.leads.LeadService
import br.com.escolamusica.api.lessons.LessonService
import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.security.Permission
import br.com.escolamusica.api.shared.security.UserToken
import org.springframework.stereotype.Service
import java.time.Clock
import java.time.LocalDate
import java.time.format.DateTimeFormatter

@Service
class HomeService(
    private val db: UserDatabase,
    private val repository: HomeRepository,
    private val lessons: LessonService,
    private val leads: LeadService,
    private val clock: Clock,
) {
    fun summary(token: UserToken): HomeSummary {
        val today = LocalDate.now(clock)
        val finance = db.asUser(token) { sql ->
            val caller = sql.caller
            if (!caller.isOwner) return@asUser null
            Finance(
                repository.money(sql, caller.schoolId, today),
                repository.openInvoices(sql, caller.schoolId, today) + repository.pendingPayouts(sql, caller.schoolId),
            )
        }
        return HomeSummary(today, finance?.money, finance?.attention.orEmpty(), todayLessons(token, today), todayTrials(token, today))
    }

    private fun todayLessons(token: UserToken, today: LocalDate): List<TodayLesson> {
        val own = lessons.ownTeacherId(token)
        return lessons.listPeriod(token, today, today).lessons
            .filter { it.lesson.status != "cancelled" && (own == null || it.lesson.teacherId == own) }
            .map { TodayLesson(it.lesson.id, it.lesson.startTime.toString(), it.lesson.roomName, it.lesson.teacherName, it.lesson.status, it.attendance.size) }
    }

    private fun todayTrials(token: UserToken, today: LocalDate): List<TodayTrial> {
        if (!db.asUser(token) { it.permissions.has(Permission.TRIAL_RESULT) }) return emptyList()
        return leads.list(token)
            .filter { it.status == "scheduled" }
            .mapNotNull { lead -> lead.trialClassAt?.let { lead to it.atZoneSameInstant(clock.zone) } }
            .filter { it.second.toLocalDate() == today }
            .sortedBy { it.second }
            .map { (lead, at) -> TodayTrial(lead.id, lead.name, at.format(TIME), lead.instrumentName, lead.teacherName) }
    }

    private class Finance(val money: MoneySummary, val attention: List<AttentionItem>)

    private companion object {
        val TIME: DateTimeFormatter = DateTimeFormatter.ofPattern("HH:mm")
    }
}
