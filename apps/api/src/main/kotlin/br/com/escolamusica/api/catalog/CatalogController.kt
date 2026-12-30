package br.com.escolamusica.api.catalog

import br.com.escolamusica.api.catalog.dto.InstrumentListResponse
import br.com.escolamusica.api.catalog.dto.PlanListResponse
import br.com.escolamusica.api.catalog.dto.RoomListResponse
import br.com.escolamusica.api.catalog.dto.toResponse
import br.com.escolamusica.api.shared.security.UserToken
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.RestController

@RestController
class CatalogController(private val catalog: CatalogService) {

    @GetMapping("/instruments")
    fun instruments(token: UserToken) = InstrumentListResponse(catalog.instruments(token).map { it.toResponse() })

    @GetMapping("/rooms")
    fun rooms(token: UserToken) = RoomListResponse(catalog.rooms(token).map { it.toResponse() })

    @GetMapping("/plans")
    fun plans(token: UserToken) = PlanListResponse(catalog.plans(token).map { it.toResponse() })
}
