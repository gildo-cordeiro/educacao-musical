package br.com.escolamusica.api.shared.time

import org.springframework.context.annotation.Bean
import org.springframework.context.annotation.Configuration
import java.time.Clock
import java.time.ZoneId

@Configuration
class TimeConfig {

    @Bean
    fun clock(): Clock = Clock.system(ZoneId.of(SCHOOL_ZONE))

    companion object {
        const val SCHOOL_ZONE = "America/Sao_Paulo"
    }
}
