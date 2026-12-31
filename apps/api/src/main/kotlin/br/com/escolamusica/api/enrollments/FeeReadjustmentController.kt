package br.com.escolamusica.api.enrollments

import br.com.escolamusica.api.enrollments.dto.FeeDifferenceListResponse
import br.com.escolamusica.api.enrollments.dto.ReadjustFeesRequest
import br.com.escolamusica.api.enrollments.dto.toResponse
import br.com.escolamusica.api.shared.security.UserToken
import jakarta.validation.Valid
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PostMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.RestController

@RestController
class FeeReadjustmentController(private val readjustment: FeeReadjustmentService) {

    @GetMapping("/enrollments/fee-differences")
    fun differences(token: UserToken) = FeeDifferenceListResponse(readjustment.differences(token).map { it.toResponse() })

    @PostMapping("/enrollments/fee-readjustment/preview")
    fun preview(token: UserToken, @Valid @RequestBody request: ReadjustFeesRequest) =
        readjustment.preview(token, request.month(), request.enrollmentIds).toResponse()

    @PostMapping("/enrollments/fee-readjustment")
    fun apply(token: UserToken, @Valid @RequestBody request: ReadjustFeesRequest) =
        readjustment.apply(token, request.month(), request.enrollmentIds).toResponse()
}
