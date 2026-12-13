package br.com.escolamusica.api.shared.database

import org.springframework.jdbc.core.simple.JdbcClient

interface SqlSession {
    fun sql(query: String): JdbcClient.StatementSpec
}
