package br.com.escolamusica.api

import org.springframework.boot.context.properties.ConfigurationProperties

@ConfigurationProperties("supabase")
data class SupabaseProperties(
    /** Project URL, e.g. https://<ref>.supabase.co, without a trailing slash. */
    val url: String,
) {
    val issuer: String get() = "$url/auth/v1"
    val jwksUri: String get() = "$issuer/.well-known/jwks.json"
}
