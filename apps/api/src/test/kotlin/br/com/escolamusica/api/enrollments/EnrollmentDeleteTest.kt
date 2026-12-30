package br.com.escolamusica.api.enrollments

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.BillingTestData
import org.junit.jupiter.api.Test
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.delete
import java.util.UUID

class EnrollmentDeleteTest : ApiTestBase() {

    private fun delete(user: UUID, id: Long): ResultActionsDsl = mockMvc.delete("/enrollments/$id") {
        header("Authorization", "Bearer ${token(sub = user)}")
    }

    private fun exists(id: Long): Boolean =
        jdbc.sql("select count(*) from enrollments where id = :i").param("i", id).query(Long::class.java).single() == 1L

    @Test
    fun `the owner deletes an enrollment made by mistake, and a second try is 404`() {
        val enrollment = BillingTestData.enrollment(jdbc, "Aluno Matricula Errada")
        delete(OWNER, enrollment).andExpect { status { isNoContent() } }
        check(!exists(enrollment))
        delete(OWNER, enrollment).andExpect { status { isNotFound() } }
    }

    @Test
    fun `an enrollment with a paid invoice stays, with the database message`() {
        val enrollment = BillingTestData.enrollment(jdbc, "Aluno Matricula Paga")
        val invoice = BillingTestData.invoiceOf(jdbc, enrollment)
        jdbc.sql("update invoices set status = 'paid', paid_on = current_date, payment_method = 'pix' where id = :i").param("i", invoice).update()
        delete(OWNER, enrollment).andExpect {
            status { isUnprocessableEntity() }
            jsonPath("$.message") { value("Esta matrícula tem mensalidade paga e não pode ser excluída. Encerre a matrícula.") }
        }
        check(exists(enrollment))
    }

    @Test
    fun `teachers get 403 and the owner of another school gets 404`() {
        val enrollment = BillingTestData.enrollment(jdbc, "Aluno Matricula Alheia")
        delete(TEACHER, enrollment).andExpect { status { isForbidden() } }
        delete(OTHER_TEACHER, enrollment).andExpect { status { isForbidden() } }
        delete(OWNER_B, enrollment).andExpect { status { isNotFound() } }
        check(exists(enrollment))
    }
}
