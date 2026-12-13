package br.com.escolamusica.api.shared.database

import org.springframework.jdbc.core.simple.JdbcClient
import org.springframework.stereotype.Component
import org.springframework.transaction.support.TransactionSynchronizationManager
import org.springframework.transaction.support.TransactionTemplate

@Component
class ServiceDatabase(
    private val jdbc: JdbcClient,
    private val transactions: TransactionTemplate,
) {
    @Suppress("UNCHECKED_CAST")
    fun <T> run(work: (ServiceSql) -> T): T {
        check(!TransactionSynchronizationManager.isActualTransactionActive()) { "run must start its own transaction" }
        return transactions.execute {
            val sql = ServiceSql(jdbc)
            try {
                work(sql)
            } finally {
                sql.close()
            }
        } as T
    }
}
