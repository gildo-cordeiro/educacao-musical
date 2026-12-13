package br.com.escolamusica.api.shared.web

import br.com.escolamusica.api.ApiTestBase
import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.security.UserToken
import jakarta.validation.Valid
import jakarta.validation.constraints.Min
import jakarta.validation.constraints.NotBlank
import org.junit.jupiter.api.Test
import org.junit.jupiter.params.ParameterizedTest
import org.junit.jupiter.params.provider.CsvSource
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.get
import org.springframework.test.web.servlet.post
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PathVariable
import org.springframework.web.bind.annotation.PostMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.RequestParam
import org.springframework.web.bind.annotation.RestController

data class ExampleRequest(@field:NotBlank(message = "Informe o nome.") val name: String?)

@RestController
class ErrorExamplesController(private val db: UserDatabase) {

    @GetMapping("/test-errors/business")
    fun business(): Unit = throw BusinessRuleException("Esse horário já está cheio.")

    @GetMapping("/test-errors/forbidden")
    fun forbidden(): Unit = throw ForbiddenException("Só o administrador da escola pode fazer isso.")

    @GetMapping("/test-errors/crash")
    fun crash(): Unit = throw IllegalStateException("internal detail")

    @GetMapping("/test-errors/sql/{kind}")
    fun sql(token: UserToken, @PathVariable kind: String): Unit = db.asUser(token) { sql ->
        val query = when (kind) {
            "raise" -> "do $$ begin raise exception 'Esse aluno já está matriculado.'; end $$"
            "unique" -> "do $$ begin raise unique_violation; end $$"
            "foreign-key" -> "do $$ begin raise foreign_key_violation; end $$"
            "not-null" -> "do $$ begin raise not_null_violation; end $$"
            "check" -> "do $$ begin raise check_violation; end $$"
            "exclusion" -> "do $$ begin raise exclusion_violation; end $$"
            "rls" -> "insert into profiles (id, name, role) values (gen_random_uuid(), 'X', 'owner')"
            else -> "select * from table_that_does_not_exist"
        }
        sql.sql(query).update()
    }

    @GetMapping("/test-errors/number/{id}")
    fun number(@PathVariable id: Long) = id

    @GetMapping("/test-errors/parameter")
    fun parameter(@RequestParam @Min(1, message = "Informe um número a partir de 1.") page: Int) = page

    @PostMapping("/test-errors/validation")
    fun validation(@Valid @RequestBody request: ExampleRequest) = request
}

class ErrorHandlerTest : ApiTestBase() {

    private fun call(path: String) = mockMvc.get(path) { header("Authorization", "Bearer ${token(sub = TEACHER)}") }

    private fun ResultActionsDsl.answers(status: Int, message: String) = andExpect {
        status { isEqualTo(status) }
        jsonPath("$.message") { value(message) }
    }

    @Test
    fun `a business rule answers 422 with its message`() {
        call("/test-errors/business").answers(422, "Esse horário já está cheio.")
    }

    @Test
    fun `a refusal by role answers 403 with its message`() {
        call("/test-errors/forbidden").answers(403, "Só o administrador da escola pode fazer isso.")
    }

    @Test
    fun `an unexpected error answers 500 without its internal text`() {
        call("/test-errors/crash").answers(500, "")
    }

    @Test
    fun `a raise exception from our SQL passes through with 422`() {
        call("/test-errors/sql/raise").answers(422, "Esse aluno já está matriculado.")
    }

    @Test
    fun `a unique violation answers 409 in Portuguese`() {
        call("/test-errors/sql/unique").answers(409, "Esse cadastro já existe.")
    }

    @ParameterizedTest
    @CsvSource(
        "foreign-key, 409, 'Não dá para concluir: esse cadastro está ligado a outros dados.'",
        "not-null, 422, 'Preencha todos os campos obrigatórios.'",
        "check, 422, 'Algum valor informado não é válido.'",
        "exclusion, 409, 'Esse horário conflita com outro já cadastrado.'",
    )
    fun `other constraint violations answer the app's texts`(kind: String, status: Int, message: String) {
        call("/test-errors/sql/$kind").answers(status, message)
    }

    @Test
    fun `a path value of the wrong type answers 400`() {
        call("/test-errors/number/abc").answers(400, ErrorHandler.UNREADABLE)
    }

    @Test
    fun `a parameter constraint answers 400 with its message`() {
        call("/test-errors/parameter?page=0").answers(400, "Informe um número a partir de 1.")
    }

    @Test
    fun `a write refused by RLS answers 403`() {
        call("/test-errors/sql/rls").answers(403, "Você não tem permissão para fazer isso.")
    }

    @Test
    fun `any other database error answers 500 without its internal text`() {
        call("/test-errors/sql/other").answers(500, "")
    }

    @Test
    fun `an unknown path answers 404 with no message`() {
        call("/does-not-exist").answers(404, "")
    }

    @Test
    fun `an invalid body answers 400 with the field's message`() {
        mockMvc.post("/test-errors/validation") {
            header("Authorization", "Bearer ${token()}")
            contentType = MediaType.APPLICATION_JSON
            content = """{"name": " "}"""
        }.answers(400, "Informe o nome.")
    }

    @Test
    fun `an unreadable body answers 400 in Portuguese`() {
        mockMvc.post("/test-errors/validation") {
            header("Authorization", "Bearer ${token()}")
            contentType = MediaType.APPLICATION_JSON
            content = "{"
        }.answers(400, ErrorHandler.UNREADABLE)
    }
}
