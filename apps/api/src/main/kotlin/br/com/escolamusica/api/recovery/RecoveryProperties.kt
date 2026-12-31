package br.com.escolamusica.api.recovery

import org.springframework.boot.context.properties.ConfigurationProperties

@ConfigurationProperties("recovery")
data class RecoveryProperties(val siteUrl: String = "https://educacao-musical.pages.dev") {
    val site: String get() = siteUrl.trimEnd('/')
}
