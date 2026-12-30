package br.com.escolamusica.api.home.dto

import br.com.escolamusica.api.home.AttentionItem
import br.com.escolamusica.api.home.HomeSummary
import br.com.escolamusica.api.home.MoneySummary
import br.com.escolamusica.api.home.MoneyTotal
import br.com.escolamusica.api.home.TodayLesson
import br.com.escolamusica.api.home.TodayTrial
import java.math.BigDecimal

data class MoneyTotalResponse(val count: Int, val total: BigDecimal)

data class MoneyResponse(val overdue: MoneyTotalResponse, val dueToday: MoneyTotalResponse, val payoutsToPay: MoneyTotalResponse)

data class AttentionResponse(val kind: String, val title: String, val detail: String, val dueDate: String?, val daysLate: Int, val amount: BigDecimal)

data class TodayLessonResponse(val id: Long, val startTime: String, val roomName: String, val teacherName: String, val status: String, val students: Int)

data class TodayTrialResponse(val id: Long, val name: String, val time: String, val instrumentName: String?, val teacherName: String?)

data class HomeResponse(
    val date: String,
    val money: MoneyResponse?,
    val attention: List<AttentionResponse>,
    val lessons: List<TodayLessonResponse>,
    val trials: List<TodayTrialResponse>,
)

private fun MoneyTotal.toResponse() = MoneyTotalResponse(count, total)

private fun MoneySummary.toResponse() = MoneyResponse(overdue.toResponse(), dueToday.toResponse(), payoutsToPay.toResponse())

private fun AttentionItem.toResponse() = AttentionResponse(kind, title, detail, dueDate?.toString(), daysLate, amount)

private fun TodayLesson.toResponse() = TodayLessonResponse(id, startTime, roomName, teacherName, status, students)

private fun TodayTrial.toResponse() = TodayTrialResponse(id, name, time, instrumentName, teacherName)

fun HomeSummary.toResponse() = HomeResponse(
    date.toString(),
    money?.toResponse(),
    attention.map { it.toResponse() },
    lessons.map { it.toResponse() },
    trials.map { it.toResponse() },
)
