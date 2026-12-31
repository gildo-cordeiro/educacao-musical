package br.com.escolamusica.api

import com.fasterxml.jackson.databind.ObjectMapper
import com.sun.net.httpserver.HttpExchange
import java.util.concurrent.CopyOnWriteArrayList

object FakeBrevo {

    data class Sent(val to: String, val subject: String, val text: String) {
        val token: String? get() = Regex("token=([A-Za-z0-9_-]+)").find(text)?.groupValues?.get(1)
    }

    private val mapper = ObjectMapper()
    val messages = CopyOnWriteArrayList<Sent>()

    fun reset() {
        messages.clear()
    }

    fun handle(exchange: HttpExchange) {
        val status = if (exchange.requestHeaders.getFirst("api-key") == "test-brevo") {
            val input = mapper.readTree(exchange.requestBody.readAllBytes())
            messages += Sent(input.path("to").path(0).path("email").asText(), input.path("subject").asText(), input.path("textContent").asText())
            201
        } else {
            401
        }
        val bytes = "{}".toByteArray()
        exchange.responseHeaders.add("Content-Type", "application/json")
        exchange.sendResponseHeaders(status, bytes.size.toLong())
        exchange.responseBody.use { it.write(bytes) }
    }

    fun await(count: Int): List<Sent> {
        val limit = System.currentTimeMillis() + 5_000
        while (messages.size < count && System.currentTimeMillis() < limit) Thread.sleep(25)
        return messages.toList()
    }

    fun quiet(): List<Sent> {
        Thread.sleep(400)
        return messages.toList()
    }
}
