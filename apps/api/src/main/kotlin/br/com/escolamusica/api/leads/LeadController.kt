package br.com.escolamusica.api.leads

import br.com.escolamusica.api.leads.dto.LeadIdResponse
import br.com.escolamusica.api.leads.dto.LeadListResponse
import br.com.escolamusica.api.leads.dto.LeadStatusRequest
import br.com.escolamusica.api.leads.dto.LeadStudentRequest
import br.com.escolamusica.api.leads.dto.SaveLeadRequest
import br.com.escolamusica.api.leads.dto.toResponse
import br.com.escolamusica.api.shared.security.UserToken
import jakarta.validation.Valid
import org.springframework.http.HttpStatus
import org.springframework.web.bind.annotation.DeleteMapping
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PathVariable
import org.springframework.web.bind.annotation.PostMapping
import org.springframework.web.bind.annotation.PutMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.ResponseStatus
import org.springframework.web.bind.annotation.RestController

@RestController
class LeadController(private val leads: LeadService) {

    @GetMapping("/leads")
    fun list(token: UserToken) = LeadListResponse(leads.list(token).map { it.toResponse() })

    @PostMapping("/leads")
    @ResponseStatus(HttpStatus.CREATED)
    fun create(token: UserToken, @Valid @RequestBody request: SaveLeadRequest) =
        LeadIdResponse(leads.create(token, request.toCommand()))

    @PutMapping("/leads/{id}")
    fun update(token: UserToken, @PathVariable id: Long, @Valid @RequestBody request: SaveLeadRequest) =
        LeadIdResponse(leads.update(token, id, request.toCommand()))

    @PutMapping("/leads/{id}/status")
    fun setStatus(token: UserToken, @PathVariable id: Long, @Valid @RequestBody request: LeadStatusRequest) =
        LeadIdResponse(leads.setStatus(token, id, request.status))

    @PutMapping("/leads/{id}/student")
    fun markEnrolled(token: UserToken, @PathVariable id: Long, @Valid @RequestBody request: LeadStudentRequest) =
        LeadIdResponse(leads.markEnrolled(token, id, request.studentId))

    @DeleteMapping("/leads/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    fun delete(token: UserToken, @PathVariable id: Long) {
        leads.delete(token, id)
    }
}
