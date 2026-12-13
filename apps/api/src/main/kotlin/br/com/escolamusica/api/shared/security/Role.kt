package br.com.escolamusica.api.shared.security

enum class Role(val value: String) {
    OWNER("owner"),
    TEACHER("teacher"),
    ;

    companion object {
        fun of(value: String): Role = parse(value) ?: error("unknown role $value")

        fun parse(value: String): Role? = entries.firstOrNull { it.value == value }
    }
}
