package br.com.escolamusica.api.shared.security

import org.springframework.boot.context.properties.ConfigurationProperties

@ConfigurationProperties("supabase")
data class SupabaseProperties(val url: String, val secretKey: String = "") {
    val issuer: String get() = "${url.trimEnd('/')}/auth/v1"
    val jwksUri: String get() = "$issuer/.well-known/jwks.json"
}
