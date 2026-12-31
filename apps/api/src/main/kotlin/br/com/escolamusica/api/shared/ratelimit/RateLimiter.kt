package br.com.escolamusica.api.shared.ratelimit

import br.com.escolamusica.api.shared.web.TooManyRequestsException
import jakarta.servlet.http.HttpServletRequest
import org.springframework.stereotype.Component
import java.time.Clock
import java.time.Duration
import java.util.concurrent.ConcurrentHashMap

@Component
class RateLimiter(private val clock: Clock) {

    private class Window(val endsAt: Long, var count: Int)

    private val windows = ConcurrentHashMap<String, Window>()

    fun check(group: String, key: String, limit: Int, window: Duration) {
        val now = clock.millis()
        if (windows.size > MAX_ENTRIES) windows.entries.removeIf { it.value.endsAt <= now }
        val current = windows.compute("$group|$key") { _, old ->
            if (old == null || old.endsAt <= now) Window(now + window.toMillis(), 1) else old.apply { count += 1 }
        }!!
        if (current.count > limit) throw TooManyRequestsException("Muitos pedidos. Espere um pouco e tente de novo.")
    }

    private companion object {
        const val MAX_ENTRIES = 10_000
    }
}

fun HttpServletRequest.clientIp(): String =
    getHeader("X-Forwarded-For")?.split(',')?.lastOrNull()?.trim()?.takeIf { it.isNotEmpty() } ?: remoteAddr
