package br.com.escolamusica.api.shared.security

enum class Role(val value: String) {
    OWNER("owner"),
    TEACHER("teacher"),
    ;

    companion object {
        fun of(value: String): Role = entries.first { it.value == value }
    }
}
