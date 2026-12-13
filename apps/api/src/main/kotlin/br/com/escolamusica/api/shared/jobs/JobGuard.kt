package br.com.escolamusica.api.shared.jobs

import br.com.escolamusica.api.shared.web.ForbiddenException
import br.com.escolamusica.api.shared.web.ServiceUnavailableException
import org.springframework.beans.factory.annotation.Value
import org.springframework.stereotype.Component
import java.security.MessageDigest

@Component
class JobGuard(@Value("\${jobs.token}") private val expected: String) {

    fun check(given: String?) {
        if (expected.isBlank()) throw ServiceUnavailableException("As tarefas agendadas não estão configuradas.")
        val matches = given != null && MessageDigest.isEqual(given.toByteArray(), expected.toByteArray())
        if (!matches) throw ForbiddenException("Token da tarefa inválido.")
    }

    companion object {
        const val HEADER = "X-Job-Token"
    }
}
