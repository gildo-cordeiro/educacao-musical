package br.com.escolamusica.api.notifications

import java.math.BigDecimal
import java.math.RoundingMode

object Brl {

    fun format(amount: BigDecimal): String {
        val cents = amount.setScale(2, RoundingMode.HALF_UP).abs().toPlainString()
        val whole = cents.substringBefore('.').reversed().chunked(3).joinToString(".").reversed()
        val sign = if (amount.signum() < 0) "-" else ""
        return "R$ $sign$whole,${cents.substringAfter('.')}"
    }
}
