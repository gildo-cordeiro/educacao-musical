package br.com.escolamusica.api.slots

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test
import java.time.LocalTime

class SlotRulesTest {

    @Test
    fun `the label names the weekday in Portuguese and the time with two digits`() {
        assertEquals("domingo às 09:05", SlotRules.label(0, LocalTime.of(9, 5)))
        assertEquals("terça às 14:00", SlotRules.label(2, LocalTime.of(14, 0)))
        assertEquals("sábado às 18:30", SlotRules.label(6, LocalTime.of(18, 30)))
    }

    @Test
    fun `two classes overlap when one starts before the other ends`() {
        assertTrue(SlotRules.overlaps(LocalTime.of(14, 0), 60, LocalTime.of(14, 30), 60))
        assertTrue(SlotRules.overlaps(LocalTime.of(14, 30), 30, LocalTime.of(14, 0), 60))
    }

    @Test
    fun `back to back classes do not overlap`() {
        assertFalse(SlotRules.overlaps(LocalTime.of(14, 0), 60, LocalTime.of(15, 0), 60))
        assertFalse(SlotRules.overlaps(LocalTime.of(15, 0), 60, LocalTime.of(14, 0), 60))
    }

    @Test
    fun `an individual slot has one spot and a group slot at least two`() {
        assertNull(SlotRules.capacityError(SlotKind.INDIVIDUAL, 1))
        assertNull(SlotRules.capacityError(SlotKind.GROUP, 2))
        assertEquals("Horário individual tem 1 vaga.", SlotRules.capacityError(SlotKind.INDIVIDUAL, 2))
        assertEquals("Horário em grupo tem pelo menos 2 vagas.", SlotRules.capacityError(SlotKind.GROUP, 1))
    }
}
