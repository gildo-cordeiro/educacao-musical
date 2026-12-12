package br.com.escolamusica.api

import org.springframework.jdbc.core.simple.JdbcClient
import org.springframework.security.oauth2.jwt.Jwt
import org.springframework.stereotype.Component
import org.springframework.transaction.support.TransactionSynchronizationManager
import org.springframework.transaction.support.TransactionTemplate
import java.util.Base64

/**
 * Runs database work as the signed-in user, the way Supabase's REST API does, so RLS and the SQL functions
 * apply exactly as they do for the app (ADR 0033, step 1 of the migration).
 */
@Component
class UserDatabase(
    private val jdbc: JdbcClient,
    private val transactions: TransactionTemplate,
) {
    // execute() is typed as nullable for Java callers; it returns whatever `work` returns.
    @Suppress("UNCHECKED_CAST")
    fun <T> asUser(jwt: Jwt, work: (JdbcClient) -> T): T {
        // Inside an outer transaction the role and claims would last past `work`, until that transaction ends.
        check(!TransactionSynchronizationManager.isActualTransactionActive()) { "asUser must start its own transaction" }
        return transactions.execute {
            // `set local` and is_local = true end with the transaction, so nothing leaks to the next request on this connection.
            jdbc.sql("set local role authenticated").update()
            // SET ROLE doesn't apply the role's own settings; this is the timeout Supabase gives `authenticated`.
            jdbc.sql("set local statement_timeout = '8s'").update()
            jdbc.sql(
                // Supabase's auth.uid() reads request.jwt.claims; the local test stub reads request.jwt.claim.sub.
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
