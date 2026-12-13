package br.com.escolamusica.api.payouts

import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.BusinessRuleException
import br.com.escolamusica.api.shared.web.NotFoundException
import org.springframework.stereotype.Service
import java.time.Clock
import java.time.LocalDate
import java.time.YearMonth

@Service
class PayoutService(
    private val db: UserDatabase,
    private val repository: PayoutRepository,
    private val clock: Clock,
) {
    fun ofMonth(token: UserToken, month: YearMonth): List<Payout> = db.asUser(token) { sql ->
        val caller = sql.caller
        caller.requireOwner()
        repository.listOfMonth(sql, caller.schoolId, month.atDay(1))
    }

    fun markPaid(token: UserToken, ids: List<Long>, paidOn: LocalDate): Int = db.asUser(token) { sql ->
        val caller = sql.caller
        caller.requireOwner()
        if (paidOn.isAfter(LocalDate.now(clock))) throw BusinessRuleException("A data do pagamento não pode ser no futuro.")
        repository.markPaid(sql, caller.schoolId, ids, paidOn)
    }

    fun undoPayment(token: UserToken, id: Long) {
        db.asUser(token) { sql ->
            val caller = sql.caller
            caller.requireOwner()
            if (!repository.exists(sql, caller.schoolId, id)) throw NotFoundException("Repasse não encontrado.")
            repository.markPending(sql, caller.schoolId, id)
            repository.deleteIfInvoiceUnpaid(sql, caller.schoolId, id)
        }
    }
}
