package br.com.escolamusica.api.notifications

import br.com.escolamusica.api.notifications.dto.DailySummaryResponse
import br.com.escolamusica.api.shared.jobs.JobGuard
import org.springframework.web.bind.annotation.PostMapping
import org.springframework.web.bind.annotation.RequestHeader
import org.springframework.web.bind.annotation.RestController

@RestController
class DailySummaryController(private val guard: JobGuard, private val summary: DailySummaryService) {

    @PostMapping("/jobs/daily-summary")
    fun run(@RequestHeader(JobGuard.HEADER, required = false) jobToken: String?): DailySummaryResponse {
        guard.check(jobToken)
        return summary.run().let { DailySummaryResponse(it.sent, it.removed) }
    }
}
