package br.com.escolamusica.api.payouts

import java.math.BigDecimal
import java.time.LocalDate

data class Payout(
    val id: Long,
    val amount: BigDecimal,
    val paid: Boolean,
    val paidOn: LocalDate?,
    val teacherId: Long,
    val teacherName: String,
    val teacherPixKey: String?,
    val referenceMonth: LocalDate,
    val studentName: String,
    val instrumentName: String,
)

data class SchoolPayoutGroup(val teacherId: Long, val teacherName: String, val paid: Boolean, val payouts: Long, val total: BigDecimal)

data class PayoutGroup(val paid: Boolean, val paidOn: LocalDate?, val payouts: Long, val total: BigDecimal)

data class PayoutDetail(
    val id: Long,
    val amount: BigDecimal,
    val paid: Boolean,
    val paidOn: LocalDate?,
    val studentName: String,
    val instrumentName: String,
)

data class MyPayouts(val groups: List<PayoutGroup>, val details: List<PayoutDetail>?) {
    val received: BigDecimal get() = groups.filter { it.paid }.fold(BigDecimal.ZERO) { sum, group -> sum + group.total }
    val toReceive: BigDecimal get() = groups.filter { !it.paid }.fold(BigDecimal.ZERO) { sum, group -> sum + group.total }
    val receivedCount: Long get() = groups.filter { it.paid }.sumOf { it.payouts }
    val toReceiveCount: Long get() = groups.filter { !it.paid }.sumOf { it.payouts }
}
