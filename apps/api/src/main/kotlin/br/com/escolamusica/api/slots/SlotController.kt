package br.com.escolamusica.api.slots

import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.slots.dto.SaveSlotRequest
import br.com.escolamusica.api.slots.dto.SlotIdResponse
import br.com.escolamusica.api.slots.dto.SlotListResponse
import br.com.escolamusica.api.slots.dto.toResponse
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
class SlotController(private val slots: SlotService) {

    @GetMapping("/slots")
    fun list(token: UserToken) = SlotListResponse(slots.list(token).map { it.toResponse() })

    @PostMapping("/slots")
    @ResponseStatus(HttpStatus.CREATED)
    fun create(token: UserToken, @Valid @RequestBody request: SaveSlotRequest) =
        SlotIdResponse(slots.create(token, request.toCommand()))

    @PutMapping("/slots/{id}")
    fun update(token: UserToken, @PathVariable id: Long, @Valid @RequestBody request: SaveSlotRequest) =
        SlotIdResponse(slots.update(token, id, request.toCommand()))

    @DeleteMapping("/slots/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    fun delete(token: UserToken, @PathVariable id: Long) {
        slots.delete(token, id)
    }
}
