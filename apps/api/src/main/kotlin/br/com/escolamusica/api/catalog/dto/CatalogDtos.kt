package br.com.escolamusica.api.catalog.dto

import br.com.escolamusica.api.catalog.Instrument
import br.com.escolamusica.api.catalog.Plan
import br.com.escolamusica.api.catalog.Room
import java.math.BigDecimal

data class InstrumentResponse(val id: Long, val name: String, val priceTier: String)

data class InstrumentListResponse(val instruments: List<InstrumentResponse>)

data class RoomResponse(val id: Long, val name: String)

data class RoomListResponse(val rooms: List<RoomResponse>)

data class PlanResponse(val id: Long, val name: String, val classesPerWeek: Int, val drumsPrice: BigDecimal, val standardPrice: BigDecimal)

data class PlanListResponse(val plans: List<PlanResponse>)

fun Instrument.toResponse() = InstrumentResponse(id, name, priceTier)

fun Room.toResponse() = RoomResponse(id, name)

fun Plan.toResponse() = PlanResponse(id, name, classesPerWeek, drumsPrice, standardPrice)
