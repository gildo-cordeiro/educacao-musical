package br.com.escolamusica.api.shared.security

enum class Role(val value: String) {
    OWNER("owner"),
    TEACHER("teacher"),
    ;

    companion object {
        fun of(value: String): Role = entries.firstOrNull { it.value == value } ?: error("unknown role $value")
    }
}
