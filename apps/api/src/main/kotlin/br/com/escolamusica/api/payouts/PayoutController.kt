package br.com.escolamusica.api.payouts

import br.com.escolamusica.api.payouts.dto.MarkPaidRequest
import br.com.escolamusica.api.payouts.dto.MarkedPaidResponse
import br.com.escolamusica.api.payouts.dto.MyPayoutsResponse
import br.com.escolamusica.api.payouts.dto.PayoutMonthResponse
import br.com.escolamusica.api.payouts.dto.toResponse
import br.com.escolamusica.api.shared.security.UserToken
import jakarta.validation.Valid
import org.springframework.format.annotation.DateTimeFormat
import org.springframework.http.HttpStatus
import org.springframework.web.bind.annotation.DeleteMapping
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PathVariable
import org.springframework.web.bind.annotation.PostMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.RequestParam
import org.springframework.web.bind.annotation.ResponseStatus
import org.springframework.web.bind.annotation.RestController
import java.time.YearMonth

@RestController
class PayoutController(private val payouts: PayoutService) {

    @GetMapping("/payouts")
    fun ofMonth(
        token: UserToken,
        @RequestParam @DateTimeFormat(pattern = "yyyy-MM") month: YearMonth,
    ) = PayoutMonthResponse(payouts.ofMonth(token, month).map { it.toResponse() })

    @GetMapping("/payouts/mine")
    fun mine(
        token: UserToken,
        @RequestParam @DateTimeFormat(pattern = "yyyy-MM") month: YearMonth,
    ): MyPayoutsResponse = payouts.mine(token, month).toResponse()

    @PostMapping("/payouts/paid")
    fun markPaid(token: UserToken, @Valid @RequestBody request: MarkPaidRequest) =
        MarkedPaidResponse(payouts.markPaid(token, request.ids!!, request.paidOn!!))

    @DeleteMapping("/payouts/{id}/payment")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    fun undoPayment(token: UserToken, @PathVariable id: Long) {
        payouts.undoPayment(token, id)
    }
}
