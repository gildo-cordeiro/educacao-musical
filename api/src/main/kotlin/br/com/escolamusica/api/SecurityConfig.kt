package br.com.escolamusica.api

import org.springframework.context.annotation.Bean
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

@Configuration
class SecurityConfig {

    @Bean
    fun securityFilterChain(http: HttpSecurity): SecurityFilterChain {
        http {
            authorizeHttpRequests {
                authorize("/actuator/health", permitAll)
                authorize(anyRequest, authenticated)
            }
            oauth2ResourceServer { jwt { } }
            sessionManagement { sessionCreationPolicy = SessionCreationPolicy.STATELESS }
            // Bearer tokens only, no cookies, so there is no session for CSRF to ride on.
            csrf { disable() }
        }
        return http.build()
    }

    /**
     * Checks Supabase access tokens with the project's public keys (ADR 0033).
     * Supabase signs with ES256 by default; RS256 is the other asymmetric choice in its dashboard.
     */
    @Bean
    fun jwtDecoder(supabase: SupabaseProperties): JwtDecoder {
        val decoder = NimbusJwtDecoder.withJwkSetUri(supabase.jwksUri)
            .jwsAlgorithms { it.add(SignatureAlgorithm.ES256); it.add(SignatureAlgorithm.RS256) }
            .build()
        decoder.setJwtValidator(
            DelegatingOAuth2TokenValidator(
                JwtValidators.createDefaultWithIssuer(supabase.issuer),
                JwtClaimValidator<Any?>(JwtClaimNames.AUD) { aud -> aud == "authenticated" || (aud is Collection<*> && "authenticated" in aud) },
                JwtClaimValidator<String?>(JwtClaimNames.SUB) { !it.isNullOrBlank() },
            ),
        )
        return decoder
    }
}
