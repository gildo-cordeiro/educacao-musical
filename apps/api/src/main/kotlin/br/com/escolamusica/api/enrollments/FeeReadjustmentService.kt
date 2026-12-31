package br.com.escolamusica.api.enrollments

import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.database.UserSql
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.BadRequestException
import br.com.escolamusica.api.shared.web.BusinessRuleException
import org.springframework.stereotype.Service
import java.time.Clock
import java.time.LocalDate
import java.time.YearMonth

@Service
class FeeReadjustmentService(
    private val db: UserDatabase,
    private val repository: FeeReadjustmentRepository,
    private val clock: Clock,
) {
    fun differences(token: UserToken): List<FeeDifference> = db.asUser(token) { sql ->
        sql.caller.requireOwner()
        repository.differences(sql, sql.caller.schoolId)
    }

    fun preview(token: UserToken, from: YearMonth, enrollmentIds: List<Long>): FeeReadjustmentSummary = db.asUser(token) { sql ->
        val school = checked(sql, from, enrollmentIds)
        repository.summary(sql, school, enrollmentIds.distinct(), from.atDay(1))
    }

    fun apply(token: UserToken, from: YearMonth, enrollmentIds: List<Long>): FeeReadjustmentSummary = db.asUser(token) { sql ->
        val school = checked(sql, from, enrollmentIds)
        val ids = enrollmentIds.distinct()
        val first = from.atDay(1)
        val summary = repository.summary(sql, school, ids, first)
        val untouched = repository.openInvoicesBefore(sql, ids, first)
        repository.applyPlanFees(sql, school, ids)
        untouched.forEach { repository.restoreInvoice(sql, it) }
        repository.syncOpenInvoices(sql, ids, first)
        summary
    }

    private fun checked(sql: UserSql, from: YearMonth, enrollmentIds: List<Long>): Long {
        val caller = sql.caller
        caller.requireOwner()
        val thisMonth = YearMonth.from(LocalDate.now(clock))
        if (from != thisMonth && from != thisMonth.plusMonths(1)) throw BadRequestException("Escolha o mês atual ou o próximo.")
        if (enrollmentIds.isEmpty()) throw BadRequestException("Escolha ao menos uma matrícula.")
        val current = repository.differences(sql, caller.schoolId).map { it.enrollmentId }.toSet()
        if (!current.containsAll(enrollmentIds)) throw BusinessRuleException("A lista mudou. Abra o reajuste de novo.")
        return caller.schoolId
    }
}
