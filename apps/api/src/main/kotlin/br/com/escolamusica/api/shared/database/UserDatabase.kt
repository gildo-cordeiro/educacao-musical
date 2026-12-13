package br.com.escolamusica.api.shared.database

import br.com.escolamusica.api.shared.security.UserToken
import org.springframework.jdbc.core.simple.JdbcClient
import org.springframework.stereotype.Component
import org.springframework.transaction.support.TransactionSynchronizationManager
import org.springframework.transaction.support.TransactionTemplate

@Component
class UserDatabase(
    private val jdbc: JdbcClient,
    private val transactions: TransactionTemplate,
) {
    @Suppress("UNCHECKED_CAST")
    fun <T> asUser(token: UserToken, work: (UserSql) -> T): T {
        check(!TransactionSynchronizationManager.isActualTransactionActive()) { "asUser must start its own transaction" }
        return transactions.execute {
            jdbc.sql("set local role authenticated").update()
            jdbc.sql("set local statement_timeout = '8s'").update()
            jdbc.sql(
                """
                select set_config('request.jwt.claims', :claims, true), set_config('request.jwt.claim.sub', :sub, true),
                       set_config('request.headers', json_build_object('x-role', cast(:role as text))::text, true)
                """,
            )
                .param("claims", token.claimsJson)
                .param("sub", token.userId.toString())
                .param("role", token.requestedRole?.value)
                .query()
                .singleRow()
            val sql = UserSql(jdbc, token.userId, token.requestedRole)
            try {
                work(sql)
            } finally {
                sql.close()
            }
        } as T
    }
}
