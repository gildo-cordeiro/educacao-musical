package br.com.escolamusica.api.notifications

import java.math.BigDecimal
import kotlin.test.Test
import kotlin.test.assertEquals

class BrlTest {

    @Test
    fun `formats reais with dot thousands and comma cents`() {
        assertEquals("R$ 0,00", Brl.format(BigDecimal.ZERO))
        assertEquals("R$ 150,00", Brl.format(BigDecimal("150")))
        assertEquals("R$ 1.234,50", Brl.format(BigDecimal("1234.5")))
        assertEquals("R$ 1.234.567,89", Brl.format(BigDecimal("1234567.891")))
        assertEquals("R$ 0,13", Brl.format(BigDecimal("0.125")))
    }
}
