package br.com.escolamusica.api.shared.security

import org.junit.jupiter.api.Test
import kotlin.test.assertEquals

class SupabasePropertiesTest {

    @Test
    fun `issuer and JWKS address come from the project URL`() {
        val supabase = SupabaseProperties("https://abc.supabase.co")
        assertEquals("https://abc.supabase.co/auth/v1", supabase.issuer)
        assertEquals("https://abc.supabase.co/auth/v1/.well-known/jwks.json", supabase.jwksUri)
    }

    @Test
    fun `a trailing slash in the URL is ignored`() {
        assertEquals("https://abc.supabase.co/auth/v1", SupabaseProperties("https://abc.supabase.co/").issuer)
    }
}
