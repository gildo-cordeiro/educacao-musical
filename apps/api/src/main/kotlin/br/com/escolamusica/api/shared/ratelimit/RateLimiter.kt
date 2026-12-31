package br.com.escolamusica.api.shared.ratelimit

import br.com.escolamusica.api.shared.web.TooManyRequestsException
import jakarta.servlet.http.HttpServletRequest
import org.springframework.stereotype.Component
import java.time.Clock
import java.time.Duration
import java.util.concurrent.ConcurrentHashMap

@Component
class RateLimiter(private val clock: Clock) {

    private class Window(val endsAt: Long, val count: Int)

    private val windows = ConcurrentHashMap<String, Window>()

    fun check(group: String, key: String, limit: Int, window: Duration) {
        val now = clock.millis()
        if (windows.size > MAX_ENTRIES) windows.entries.removeIf { it.value.endsAt <= now }
        var count = 0
        windows.compute("$group|$key") { _, old ->
            val next = if (old == null || old.endsAt <= now) Window(now + window.toMillis(), 1) else Window(old.endsAt, old.count + 1)
            count = next.count
            next
        }
        if (count > limit) throw TooManyRequestsException("Muitos pedidos. Espere um pouco e tente de novo.")
    }

    private companion object {
        const val MAX_ENTRIES = 10_000
    }
}

fun HttpServletRequest.clientIp(): String =
    getHeader("X-Forwarded-For")?.split(',')?.lastOrNull()?.trim()?.takeIf { it.isNotEmpty() } ?: remoteAddr
