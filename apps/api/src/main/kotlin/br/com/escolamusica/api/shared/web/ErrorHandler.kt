package br.com.escolamusica.api.shared.web

import org.postgresql.util.PSQLException
import org.slf4j.LoggerFactory
import org.springframework.beans.TypeMismatchException
import org.springframework.dao.DataAccessException
import org.springframework.http.HttpStatus
import org.springframework.http.HttpStatusCode
import org.springframework.http.ResponseEntity
import org.springframework.http.converter.HttpMessageNotReadableException
import org.springframework.web.ErrorResponse
import org.springframework.web.bind.MethodArgumentNotValidException
import org.springframework.web.bind.annotation.ExceptionHandler
import org.springframework.web.bind.annotation.RestControllerAdvice
import org.springframework.web.method.annotation.HandlerMethodValidationException

data class ApiError(val message: String)

@RestControllerAdvice
class ErrorHandler {

    private val log = LoggerFactory.getLogger(ErrorHandler::class.java)

    @ExceptionHandler(ApiException::class)
    fun refused(e: ApiException) = answer(e.status, e.message)

    @ExceptionHandler(MethodArgumentNotValidException::class)
    fun invalid(e: MethodArgumentNotValidException) =
        answer(HttpStatus.BAD_REQUEST, e.bindingResult.allErrors.firstOrNull()?.defaultMessage ?: UNREADABLE)

    @ExceptionHandler(HandlerMethodValidationException::class)
    fun invalidParameter(e: HandlerMethodValidationException) =
        answer(HttpStatus.BAD_REQUEST, e.allErrors.firstOrNull()?.defaultMessage ?: UNREADABLE)

    @ExceptionHandler(TypeMismatchException::class)
    fun wrongType(e: TypeMismatchException) = answer(HttpStatus.BAD_REQUEST, UNREADABLE)

    @ExceptionHandler(HttpMessageNotReadableException::class)
    fun unreadable(e: HttpMessageNotReadableException) = answer(HttpStatus.BAD_REQUEST, UNREADABLE)

    @ExceptionHandler(DataAccessException::class)
    fun database(e: DataAccessException): ResponseEntity<ApiError> {
        val sqlError = generateSequence<Throwable>(e) { it.cause }.filterIsInstance<PSQLException>().firstOrNull()
        val known = when (sqlError?.sqlState) {
            "P0001" -> sqlError.serverErrorMessage?.message?.let { HttpStatus.UNPROCESSABLE_ENTITY to it }
            else -> SQL_STATES[sqlError?.sqlState]
        }
        if (known == null) return unexpected(e)
        return answer(known.first, known.second)
    }

    @ExceptionHandler(Exception::class)
    fun unexpected(e: Exception): ResponseEntity<ApiError> {
        if (e is ErrorResponse) {
            if (e.statusCode.is5xxServerError) log.error("Unexpected error", e)
            return answer(e.statusCode, "")
        }
        log.error("Unexpected error", e)
        return answer(HttpStatus.INTERNAL_SERVER_ERROR, "")
    }

    private fun answer(status: HttpStatusCode, message: String) = ResponseEntity.status(status).body(ApiError(message))

    companion object {
        const val UNREADABLE = "Os dados enviados estão incompletos ou num formato inválido."

        val SQL_STATES = mapOf(
            "23505" to (HttpStatus.CONFLICT to "Esse cadastro já existe."),
            "23503" to (HttpStatus.CONFLICT to "Não dá para concluir: esse cadastro está ligado a outros dados."),
            "23502" to (HttpStatus.UNPROCESSABLE_ENTITY to "Preencha todos os campos obrigatórios."),
            "23514" to (HttpStatus.UNPROCESSABLE_ENTITY to "Algum valor informado não é válido."),
            "23P01" to (HttpStatus.CONFLICT to "Esse horário conflita com outro já cadastrado."),
            "42501" to (HttpStatus.FORBIDDEN to "Você não tem permissão para fazer isso."),
        )
    }
}
