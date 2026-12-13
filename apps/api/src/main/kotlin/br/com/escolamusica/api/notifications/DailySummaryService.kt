package br.com.escolamusica.api.notifications

import br.com.escolamusica.api.invoices.InvoiceService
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

private class Claimed(val body: String, val targets: List<PushTarget>)

@Service
class DailySummaryService(
    private val service: ServiceDatabase,
    private val repository: NotificationRepository,
    private val notifications: NotificationService,
    private val invoices: InvoiceService,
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
            val claimed = claim(school, today) ?: continue
            val payload = mapper.writeValueAsBytes(mapOf("title" to TITLE, "body" to claimed.body))
            val gone = mutableListOf<Long>()
            for (target in claimed.targets) {
                when (gateway.send(target, payload, keys)) {
                    PushResult.SENT -> sent++
                    PushResult.GONE -> gone += target.id
                    PushResult.FAILED -> Unit
                }
            }
            service.run { repository.deleteSubscriptions(it, gone) }
            removed += gone.size
        }
        return DailySummaryResult(sent, removed)
    }

    private fun claim(school: Long, today: LocalDate): Claimed? = service.run { sql ->
        val lines = lines(repository.moneySummary(sql, school, today))
        if (lines.isEmpty() || !repository.markRun(sql, school, today)) return@run null
        Claimed(lines.joinToString("\n"), repository.ownerSubscriptions(sql, school))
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
    }
}
