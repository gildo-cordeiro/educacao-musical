package br.com.escolamusica.api.catalog

import br.com.escolamusica.api.catalog.dto.CatalogIdResponse
import br.com.escolamusica.api.catalog.dto.InstrumentListResponse
import br.com.escolamusica.api.catalog.dto.PlanListResponse
import br.com.escolamusica.api.catalog.dto.RoomListResponse
import br.com.escolamusica.api.catalog.dto.SaveInstrumentRequest
import br.com.escolamusica.api.catalog.dto.SavePlanRequest
import br.com.escolamusica.api.catalog.dto.SaveRoomRequest
import br.com.escolamusica.api.catalog.dto.toResponse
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
class CatalogController(private val catalog: CatalogService) {

    @GetMapping("/instruments")
    fun instruments(token: UserToken) = InstrumentListResponse(catalog.instruments(token).map { it.toResponse() })

    @PostMapping("/instruments")
    @ResponseStatus(HttpStatus.CREATED)
    fun createInstrument(token: UserToken, @Valid @RequestBody request: SaveInstrumentRequest) =
        CatalogIdResponse(catalog.createInstrument(token, request.toCommand()))

    @PutMapping("/instruments/{id}")
    fun updateInstrument(token: UserToken, @PathVariable id: Long, @Valid @RequestBody request: SaveInstrumentRequest) =
        CatalogIdResponse(catalog.updateInstrument(token, id, request.toCommand()))

    @DeleteMapping("/instruments/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    fun deleteInstrument(token: UserToken, @PathVariable id: Long) {
        catalog.deleteInstrument(token, id)
    }

    @GetMapping("/rooms")
    fun rooms(token: UserToken) = RoomListResponse(catalog.rooms(token).map { it.toResponse() })

    @PostMapping("/rooms")
    @ResponseStatus(HttpStatus.CREATED)
    fun createRoom(token: UserToken, @Valid @RequestBody request: SaveRoomRequest) =
        CatalogIdResponse(catalog.createRoom(token, request.toCommand()))

    @PutMapping("/rooms/{id}")
    fun updateRoom(token: UserToken, @PathVariable id: Long, @Valid @RequestBody request: SaveRoomRequest) =
        CatalogIdResponse(catalog.updateRoom(token, id, request.toCommand()))

    @DeleteMapping("/rooms/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    fun deleteRoom(token: UserToken, @PathVariable id: Long) {
        catalog.deleteRoom(token, id)
    }

    @GetMapping("/plans")
    fun plans(token: UserToken) = PlanListResponse(catalog.plans(token).map { it.toResponse() })

    @PostMapping("/plans")
    @ResponseStatus(HttpStatus.CREATED)
    fun createPlan(token: UserToken, @Valid @RequestBody request: SavePlanRequest) =
        CatalogIdResponse(catalog.createPlan(token, request.toCommand()))

    @PutMapping("/plans/{id}")
    fun updatePlan(token: UserToken, @PathVariable id: Long, @Valid @RequestBody request: SavePlanRequest) =
        CatalogIdResponse(catalog.updatePlan(token, id, request.toCommand()))

    @DeleteMapping("/plans/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    fun deletePlan(token: UserToken, @PathVariable id: Long) {
        catalog.deletePlan(token, id)
    }
}
