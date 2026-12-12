package br.com.escolamusica.api

import org.springframework.jdbc.core.simple.JdbcClient
import org.springframework.security.oauth2.jwt.Jwt
import org.springframework.stereotype.Component
import org.springframework.transaction.support.TransactionSynchronizationManager
import org.springframework.transaction.support.TransactionTemplate
import java.util.Base64

@Component
class UserDatabase(
    private val jdbc: JdbcClient,
    private val transactions: TransactionTemplate,
) {
    @Suppress("UNCHECKED_CAST")
    fun <T> asUser(jwt: Jwt, work: (JdbcClient) -> T): T {
        check(!TransactionSynchronizationManager.isActualTransactionActive()) { "asUser must start its own transaction" }
        return transactions.execute {
            jdbc.sql("set local role authenticated").update()
            jdbc.sql("set local statement_timeout = '8s'").update()
            jdbc.sql(
                "select set_config('request.jwt.claims', :claims, true), set_config('request.jwt.claim.sub', :sub, true)",
            )
                .param("claims", claimsJson(jwt))
                .param("sub", jwt.subject)
                .query()
                .singleRow()
            work(jdbc)
        } as T
    }

    private fun claimsJson(jwt: Jwt): String =
        String(Base64.getUrlDecoder().decode(jwt.tokenValue.split('.')[1]))
}
