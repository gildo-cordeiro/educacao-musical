package br.com.escolamusica.api.invoices

import br.com.escolamusica.api.shared.database.ServiceDatabase
import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.security.Permission
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.BusinessRuleException
import br.com.escolamusica.api.shared.web.ConflictException
import br.com.escolamusica.api.shared.web.NotFoundException
import org.springframework.stereotype.Service
import java.math.BigDecimal
import java.time.Clock
import java.time.LocalDate
import java.time.YearMonth

data class InvoiceMonth(val invoices: List<Invoice>, val today: LocalDate, val withSchoolFigures: Boolean)

@Service
class InvoiceService(
    private val db: UserDatabase,
    private val service: ServiceDatabase,
    private val repository: InvoiceRepository,
    private val clock: Clock,
) {
    fun generate(token: UserToken, month: YearMonth): Int = db.asUser(token) { sql ->
        val caller = sql.caller
        caller.requireOwner()
        val first = month.atDay(1)
        repository.activeEnrollments(sql, caller.schoolId)
            .filter { !first.isBefore(InvoiceRules.firstBillingMonth(it.billingStart)) }
            .count { repository.insertIfAbsent(sql, it.id, first, InvoiceRules.dueDate(first, it.dueDay, it.startDate), it.monthlyFee) }
    }

    fun generateForAllSchools(month: YearMonth): Int = service.run { sql ->
        val first = month.atDay(1)
        repository.activeEnrollmentsOfAllSchools(sql)
            .filter { !first.isBefore(InvoiceRules.firstBillingMonth(it.billingStart)) }
            .count { repository.insertIfAbsent(sql, it.id, first, InvoiceRules.dueDate(first, it.dueDay, it.startDate), it.monthlyFee) }
    }

    fun ofMonth(token: UserToken, month: YearMonth): InvoiceMonth = db.asUser(token) { sql ->
        val caller = sql.caller
        val first = month.atDay(1)
        if (caller.isOwner) {
            InvoiceMonth(repository.listOfMonth(sql, caller.schoolId, first), LocalDate.now(clock), withSchoolFigures = true)
        } else {
            sql.permissions.require(Permission.INVOICES_VIEW)
            InvoiceMonth(repository.listOfTeacher(sql, first, null), LocalDate.now(clock), withSchoolFigures = false)
        }
    }

    fun ofStudent(token: UserToken, studentId: Long): InvoiceMonth = db.asUser(token) { sql ->
        val caller = sql.caller
        if (caller.isOwner) {
            InvoiceMonth(repository.listOfStudent(sql, caller.schoolId, studentId), LocalDate.now(clock), withSchoolFigures = true)
        } else {
            sql.permissions.require(Permission.INVOICES_VIEW)
            InvoiceMonth(repository.listOfTeacher(sql, null, studentId), LocalDate.now(clock), withSchoolFigures = false)
        }
    }

    fun recordPayment(token: UserToken, id: Long, paidOn: LocalDate, method: PaymentMethod, cardFee: BigDecimal?) {
        db.asUser(token) { sql ->
            val caller = sql.caller
            caller.requireOwner()
            if (paidOn.isAfter(LocalDate.now(clock))) throw BusinessRuleException("A data do pagamento não pode ser no futuro.")
            val invoice = repository.find(sql, caller.schoolId, id) ?: throw NotFoundException(NOT_FOUND)
            val fee = if (method == PaymentMethod.CARD) cardFee ?: BigDecimal.ZERO else BigDecimal.ZERO
            if (fee.signum() < 0 || fee >= invoice.amount) {
                throw BusinessRuleException("A taxa da maquininha precisa ser menor que a mensalidade.")
            }
            if (!repository.markPaid(sql, caller.schoolId, id, paidOn, method, fee)) throw ConflictException("Essa mensalidade já está paga.")
        }
    }

    fun undoPayment(token: UserToken, id: Long): Boolean = db.asUser(token) { sql ->
        val caller = sql.caller
        caller.requireOwner()
        repository.find(sql, caller.schoolId, id) ?: throw NotFoundException(NOT_FOUND)
        if (!repository.markOpen(sql, caller.schoolId, id)) throw ConflictException("Essa mensalidade não está paga.")
        repository.hasPayout(sql, caller.schoolId, id)
    }

    private companion object {
        const val NOT_FOUND = "Mensalidade não encontrada."
    }
}
