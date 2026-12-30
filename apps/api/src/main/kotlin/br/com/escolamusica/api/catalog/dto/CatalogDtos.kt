package br.com.escolamusica.api.catalog.dto

import br.com.escolamusica.api.catalog.Instrument
import br.com.escolamusica.api.catalog.Plan
import br.com.escolamusica.api.catalog.Room
import br.com.escolamusica.api.catalog.SaveInstrument
import br.com.escolamusica.api.catalog.SavePlan
import br.com.escolamusica.api.catalog.SaveRoom
import jakarta.validation.constraints.DecimalMin
import jakarta.validation.constraints.Max
import jakarta.validation.constraints.Min
import jakarta.validation.constraints.NotBlank
import jakarta.validation.constraints.Pattern
import jakarta.validation.constraints.Size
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

data class CatalogIdResponse(val id: Long)

data class SaveInstrumentRequest(
    @field:NotBlank(message = "Informe o nome do instrumento.")
    @field:Size(max = 100, message = "O nome do instrumento pode ter no máximo 100 letras.")
    val name: String = "",
    @field:Pattern(regexp = "drums|standard", message = "Escolha o preço do instrumento: bateria ou padrão.")
    val priceTier: String = "standard",
) {
    fun toCommand() = SaveInstrument(name.trim(), priceTier)
}

data class SaveRoomRequest(
    @field:NotBlank(message = "Informe o nome da sala.")
    @field:Size(max = 100, message = "O nome da sala pode ter no máximo 100 letras.")
    val name: String = "",
) {
    fun toCommand() = SaveRoom(name.trim())
}

data class SavePlanRequest(
    @field:NotBlank(message = "Informe o nome do plano.")
    @field:Size(max = 100, message = "O nome do plano pode ter no máximo 100 letras.")
    val name: String = "",
    @field:Min(value = 1, message = "As aulas por semana vão de 1 a 7.")
    @field:Max(value = 7, message = "As aulas por semana vão de 1 a 7.")
    val classesPerWeek: Int = 0,
    @field:DecimalMin(value = "0.01", message = "O preço da bateria precisa ser maior que zero.")
    val drumsPrice: BigDecimal = BigDecimal.ZERO,
    @field:DecimalMin(value = "0.01", message = "O preço padrão precisa ser maior que zero.")
    val standardPrice: BigDecimal = BigDecimal.ZERO,
) {
    fun toCommand() = SavePlan(name.trim(), classesPerWeek, drumsPrice, standardPrice)
}
