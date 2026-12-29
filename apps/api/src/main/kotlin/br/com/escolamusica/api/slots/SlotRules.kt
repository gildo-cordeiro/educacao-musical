package br.com.escolamusica.api.slots

import java.time.LocalTime
import java.time.format.DateTimeFormatter

object SlotRules {

    private val WEEKDAYS = listOf("domingo", "segunda", "terça", "quarta", "quinta", "sexta", "sábado")
    private val HOUR_MINUTE = DateTimeFormatter.ofPattern("HH:mm")

    fun label(weekday: Int, startTime: LocalTime): String = "${WEEKDAYS[weekday]} às ${startTime.format(HOUR_MINUTE)}"

    fun overlaps(startA: LocalTime, durationA: Int, startB: LocalTime, durationB: Int): Boolean {
        val fromA = startA.hour * 60 + startA.minute
        val fromB = startB.hour * 60 + startB.minute
        return fromA < fromB + durationB && fromB < fromA + durationA
    }

    fun capacityError(kind: SlotKind, capacity: Int): String? = when {
        kind == SlotKind.INDIVIDUAL && capacity != 1 -> "Horário individual tem 1 vaga."
        kind == SlotKind.GROUP && capacity < 2 -> "Horário em grupo tem pelo menos 2 vagas."
        else -> null
    }
}
