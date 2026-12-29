package br.com.escolamusica.api

import org.junit.jupiter.api.Test
import org.springframework.http.HttpHeaders
import org.springframework.test.web.servlet.get
import org.springframework.test.web.servlet.options

class CorsTest : ApiTestBase() {

    @Test
    fun `the web app may call the API with a token`() {
        mockMvc.options("/profile") {
            header(HttpHeaders.ORIGIN, "https://educacao-musical.pages.dev")
            header(HttpHeaders.ACCESS_CONTROL_REQUEST_METHOD, "GET")
            header(HttpHeaders.ACCESS_CONTROL_REQUEST_HEADERS, "authorization")
        }.andExpect {
            status { isOk() }
            header { string(HttpHeaders.ACCESS_CONTROL_ALLOW_ORIGIN, "https://educacao-musical.pages.dev") }
        }
    }

    @Test
    fun `flutter run on any local port may call the API`() {
        mockMvc.options("/profile") {
            header(HttpHeaders.ORIGIN, "http://localhost:54321")
            header(HttpHeaders.ACCESS_CONTROL_REQUEST_METHOD, "GET")
        }.andExpect { status { isOk() } }
    }

    @Test
    fun `the address of a Cloudflare Pages deploy of the web app may call the API`() {
        mockMvc.options("/profile") {
            header(HttpHeaders.ORIGIN, "https://29c988ef.educacao-musical.pages.dev")
            header(HttpHeaders.ACCESS_CONTROL_REQUEST_METHOD, "GET")
            header(HttpHeaders.ACCESS_CONTROL_REQUEST_HEADERS, "authorization,x-role")
        }.andExpect {
            status { isOk() }
            header { string(HttpHeaders.ACCESS_CONTROL_ALLOW_ORIGIN, "https://29c988ef.educacao-musical.pages.dev") }
        }
    }

    @Test
    fun `a look-alike site may not`() {
        mockMvc.options("/profile") {
            header(HttpHeaders.ORIGIN, "https://educacao-musical.pages.dev.evil.example")
            header(HttpHeaders.ACCESS_CONTROL_REQUEST_METHOD, "GET")
        }.andExpect { status { isForbidden() } }
    }

    @Test
    fun `other sites may not`() {
        mockMvc.options("/profile") {
            header(HttpHeaders.ORIGIN, "https://evil.example")
            header(HttpHeaders.ACCESS_CONTROL_REQUEST_METHOD, "GET")
        }.andExpect { status { isForbidden() } }
    }

    @Test
    fun `the answer to the web app carries the allow header`() {
        mockMvc.get("/profile") {
            header(HttpHeaders.ORIGIN, "https://educacao-musical.pages.dev")
            header(HttpHeaders.AUTHORIZATION, "Bearer ${token()}")
        }.andExpect {
            header { string(HttpHeaders.ACCESS_CONTROL_ALLOW_ORIGIN, "https://educacao-musical.pages.dev") }
        }
    }

    @Test
    fun `a 401 to the web app carries the allow header so the app can renew the token`() {
        mockMvc.get("/profile") {
            header(HttpHeaders.ORIGIN, "https://educacao-musical.pages.dev")
        }.andExpect {
            status { isUnauthorized() }
            header { string(HttpHeaders.ACCESS_CONTROL_ALLOW_ORIGIN, "https://educacao-musical.pages.dev") }
        }
    }
}
