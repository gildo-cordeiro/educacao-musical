package br.com.escolamusica.api.shared.database

import org.springframework.jdbc.core.simple.JdbcClient

class ServiceSql internal constructor(private val jdbc: JdbcClient) {

    private var open = true

    internal fun close() {
        open = false
    }

    fun sql(query: String): JdbcClient.StatementSpec {
        check(open) { "ServiceSql used after its transaction ended" }
        return jdbc.sql(query)
    }
}
