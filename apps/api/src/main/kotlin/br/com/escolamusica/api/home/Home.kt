package br.com.escolamusica.api.home

import java.math.BigDecimal
import java.time.LocalDate

data class MoneyTotal(val count: Int, val total: BigDecimal)

data class MoneySummary(val overdue: MoneyTotal, val dueToday: MoneyTotal, val payoutsToPay: MoneyTotal)

data class AttentionItem(
    val kind: String,
    val title: String,
    val detail: String,
    val dueDate: LocalDate?,
    val daysLate: Int,
    val amount: BigDecimal,
)

data class TodayLesson(val id: Long, val startTime: String, val roomName: String, val teacherName: String, val status: String, val students: Int)

data class TodayTrial(val id: Long, val name: String, val time: String, val instrumentName: String?, val teacherName: String?)

data class HomeSummary(
    val date: LocalDate,
    val money: MoneySummary?,
    val attention: List<AttentionItem>,
    val lessons: List<TodayLesson>,
    val trials: List<TodayTrial>,
)
