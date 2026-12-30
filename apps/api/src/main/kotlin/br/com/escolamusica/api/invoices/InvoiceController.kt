package br.com.escolamusica.api.invoices

import br.com.escolamusica.api.invoices.dto.GeneratedResponse
import br.com.escolamusica.api.invoices.dto.InvoiceMonthResponse
import br.com.escolamusica.api.invoices.dto.RecordPaymentRequest
import br.com.escolamusica.api.invoices.dto.UndoPaymentResponse
import br.com.escolamusica.api.invoices.dto.paymentMethod
import br.com.escolamusica.api.invoices.dto.toResponse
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
class InvoiceController(private val invoices: InvoiceService) {

    @GetMapping("/invoices")
    fun ofMonth(
        token: UserToken,
        @RequestParam @DateTimeFormat(pattern = "yyyy-MM") month: YearMonth,
    ): InvoiceMonthResponse = invoices.ofMonth(token, month).toResponse()

    @GetMapping("/students/{studentId}/invoices")
    fun ofStudent(token: UserToken, @PathVariable studentId: Long): InvoiceMonthResponse = invoices.ofStudent(token, studentId).toResponse()

    @PostMapping("/invoices/generate")
    fun generate(
        token: UserToken,
        @RequestParam @DateTimeFormat(pattern = "yyyy-MM") month: YearMonth,
    ) = GeneratedResponse(invoices.generate(token, month))

    @PostMapping("/invoices/{id}/payment")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    fun recordPayment(token: UserToken, @PathVariable id: Long, @Valid @RequestBody request: RecordPaymentRequest) {
        invoices.recordPayment(token, id, request.paidOn!!, request.paymentMethod(), request.cardFee)
    }

    @DeleteMapping("/invoices/{id}/payment")
    fun undoPayment(token: UserToken, @PathVariable id: Long) = UndoPaymentResponse(invoices.undoPayment(token, id))
}
