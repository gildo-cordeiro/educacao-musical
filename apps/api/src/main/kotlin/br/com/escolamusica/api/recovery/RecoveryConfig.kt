package br.com.escolamusica.api.recovery

import org.springframework.context.annotation.Bean
import org.springframework.context.annotation.Configuration
import java.util.concurrent.Executor
import java.util.concurrent.Executors

@Configuration
class RecoveryConfig {

    @Bean
    fun emailExecutor(): Executor = Executors.newVirtualThreadPerTaskExecutor()
}
