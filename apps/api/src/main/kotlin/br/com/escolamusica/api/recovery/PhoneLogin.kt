package br.com.escolamusica.api.recovery

object PhoneLogin {
    const val DOMAIN = "tel.invalid"

    private val EMAIL = Regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$")
    private val PHONE = Regex("^55\\d{10,11}$")

    fun emailOf(login: String): String? {
        val text = login.trim()
        if (text.contains('@')) return text.lowercase().takeIf { EMAIL.matches(it) }
        var digits = text.filter { it.isDigit() }.trimStart('0')
        if (digits.length == 10 || digits.length == 11) digits = "55$digits"
        return if (PHONE.matches(digits)) "$digits@$DOMAIN" else null
    }

    fun isPhoneLogin(email: String?): Boolean = email?.endsWith("@$DOMAIN") == true

    fun formatted(email: String): String {
        val national = email.substringBefore('@').removePrefix("55")
        val area = national.take(2)
        val rest = national.drop(2)
        val split = if (rest.length == 9) 5 else 4
        return "($area) ${rest.take(split)}-${rest.drop(split)}"
    }
}
