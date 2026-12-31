package br.com.escolamusica.api.payouts

import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.security.Permission
import br.com.escolamusica.api.shared.security.Role
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.ForbiddenException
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
    fun mine(token: UserToken, month: YearMonth): MyPayouts = db.asUser(token) { sql ->
        if (sql.caller.role != Role.TEACHER) throw ForbiddenException("Só o professor tem repasses próprios.")
        sql.permissions.require(Permission.OWN_PAYOUTS)
        val first = month.atDay(1)
        val details = if (sql.permissions.has(Permission.PAYOUTS_PER_STUDENT)) repository.mineDetailed(sql, first) else null
        MyPayouts(repository.mineGrouped(sql, first), details)
    }

    fun ofMonth(token: UserToken, month: YearMonth): List<Payout> = db.asUser(token) { sql ->
        val caller = sql.caller
        val first = month.atDay(1)
        if (caller.isOwner) {
            repository.listOfMonth(sql, caller.schoolId, first)
        } else {
            sql.permissions.require(Permission.PAYOUTS_VIEW_OTHERS)
            repository.schoolGrouped(sql, first).mapIndexed { index, group ->
                Payout(
                    id = -(index + 1L),
                    amount = group.total,
                    paid = group.paid,
                    paidOn = null,
                    teacherId = group.teacherId,
                    teacherName = group.teacherName,
                    teacherPixKey = null,
                    referenceMonth = first,
                    studentName = if (group.payouts == 1L) "1 repasse" else "${group.payouts} repasses",
                    instrumentName = "",
                )
            }
        }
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
