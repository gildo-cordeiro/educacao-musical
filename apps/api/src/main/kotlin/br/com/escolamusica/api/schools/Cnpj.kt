package br.com.escolamusica.api.schools

object Cnpj {

    private val FIRST = intArrayOf(5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2)
    private val SECOND = intArrayOf(6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2)

    fun digitsOf(text: String): String = text.filter { it.isDigit() }

    fun isValid(text: String): Boolean {
        val d = digitsOf(text)
        if (d.length != 14 || d.all { it == d[0] }) return false
        val numbers = d.map { it - '0' }
        return check(numbers, FIRST) == numbers[12] && check(numbers, SECOND) == numbers[13]
    }

    private fun check(numbers: List<Int>, weights: IntArray): Int {
        val rest = weights.indices.sumOf { numbers[it] * weights[it] } % 11
        return if (rest < 2) 0 else 11 - rest
    }
}
