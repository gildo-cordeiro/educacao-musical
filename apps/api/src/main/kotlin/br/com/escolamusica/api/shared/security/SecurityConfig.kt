package br.com.escolamusica.api.shared.security

import org.springframework.beans.factory.annotation.Value
import org.springframework.context.annotation.Bean
import org.springframework.http.HttpMethod
import org.springframework.context.annotation.Configuration
import org.springframework.security.config.annotation.web.builders.HttpSecurity
import org.springframework.security.config.annotation.web.invoke
import org.springframework.security.config.http.SessionCreationPolicy
import org.springframework.security.oauth2.core.DelegatingOAuth2TokenValidator
import org.springframework.security.oauth2.jose.jws.SignatureAlgorithm
import org.springframework.security.oauth2.jwt.JwtClaimNames
import org.springframework.security.oauth2.jwt.JwtClaimValidator
import org.springframework.security.oauth2.jwt.JwtDecoder
import org.springframework.security.oauth2.jwt.JwtValidators
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder
import org.springframework.security.web.SecurityFilterChain
import org.springframework.web.cors.CorsConfiguration
import org.springframework.web.cors.CorsConfigurationSource
import org.springframework.web.cors.UrlBasedCorsConfigurationSource
import java.util.UUID

@Configuration
class SecurityConfig {

    @Bean
    fun securityFilterChain(http: HttpSecurity): SecurityFilterChain {
        http {
            authorizeHttpRequests {
                authorize("/actuator/health", permitAll)
                authorize(HttpMethod.POST, "/jobs/daily-summary", permitAll)
                authorize(HttpMethod.POST, "/password-reset/request", permitAll)
                authorize(HttpMethod.POST, "/password-reset/confirm", permitAll)
                authorize(HttpMethod.POST, "/profile/email/confirm", permitAll)
                authorize(anyRequest, authenticated)
            }
            cors { }
            oauth2ResourceServer { jwt { } }
            sessionManagement { sessionCreationPolicy = SessionCreationPolicy.STATELESS }
            csrf { disable() }
        }
        return http.build()
    }

    @Bean
    fun corsConfigurationSource(@Value("\${cors.allowed-origins}") allowedOrigins: List<String>): CorsConfigurationSource {
        val config = CorsConfiguration().apply {
            allowedOriginPatterns = allowedOrigins.map { it.trim() }.filter { it.isNotEmpty() }
            allowedMethods = listOf("GET", "POST", "PUT", "PATCH", "DELETE")
            allowedHeaders = listOf("Authorization", "Content-Type", UserToken.ROLE_HEADER)
            maxAge = 3600
        }
        return UrlBasedCorsConfigurationSource().apply { registerCorsConfiguration("/**", config) }
    }

    @Bean
    fun jwtDecoder(supabase: SupabaseProperties): JwtDecoder {
        val decoder = NimbusJwtDecoder.withJwkSetUri(supabase.jwksUri)
            .jwsAlgorithms { it.add(SignatureAlgorithm.ES256); it.add(SignatureAlgorithm.RS256) }
            .build()
        decoder.setJwtValidator(
            DelegatingOAuth2TokenValidator(
                JwtValidators.createDefaultWithIssuer(supabase.issuer),
                JwtClaimValidator<Any?>(JwtClaimNames.AUD) { aud -> aud == "authenticated" || (aud is Collection<*> && "authenticated" in aud) },
                JwtClaimValidator<String?>(JwtClaimNames.SUB) { isUuid(it) },
            ),
        )
        return decoder
    }

    private fun isUuid(value: String?): Boolean =
        value != null && runCatching { UUID.fromString(value) }.getOrNull()?.toString() == value.lowercase()
}
