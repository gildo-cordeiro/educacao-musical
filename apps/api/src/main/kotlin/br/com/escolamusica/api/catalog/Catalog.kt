package br.com.escolamusica.api.catalog

import java.math.BigDecimal

data class Instrument(val id: Long, val name: String, val priceTier: String)

data class Room(val id: Long, val name: String)

data class Plan(val id: Long, val name: String, val classesPerWeek: Int, val drumsPrice: BigDecimal, val standardPrice: BigDecimal)
