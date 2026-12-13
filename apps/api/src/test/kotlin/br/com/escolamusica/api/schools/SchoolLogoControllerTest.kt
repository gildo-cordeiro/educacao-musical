package br.com.escolamusica.api.schools

import br.com.escolamusica.api.ApiTestBase
import org.junit.jupiter.api.AfterEach
import org.junit.jupiter.api.Test
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.ResultActionsDsl
import org.springframework.test.web.servlet.delete
import org.springframework.test.web.servlet.get
import org.springframework.test.web.servlet.put
import java.util.UUID

class SchoolLogoControllerTest : ApiTestBase() {

    private val png = byteArrayOf(0x89.toByte(), 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3)

    private fun upload(user: UUID, type: String, bytes: ByteArray): ResultActionsDsl = mockMvc.put("/school/logo") {
        header("Authorization", "Bearer ${token(sub = user)}")
        contentType = MediaType.parseMediaType(type)
        content = bytes
    }

    private fun download(user: UUID) = mockMvc.get("/school/logo") { header("Authorization", "Bearer ${token(sub = user)}") }

    @AfterEach
    fun clean() {
        mockMvc.delete("/school/logo") { header("Authorization", "Bearer ${token(sub = OWNER)}") }
        mockMvc.delete("/school/logo") { header("Authorization", "Bearer ${token(sub = OWNER_B)}") }
    }

    @Test
    fun `the administrator saves the logo and everyone in the school sees it, nobody else`() {
        upload(OWNER, "image/png", png).andExpect { status { isNoContent() } }
        for (user in listOf(OWNER, TEACHER, OTHER_TEACHER)) {
            download(user).andExpect {
                status { isOk() }
                content { contentType("image/png") }
                content { bytes(png) }
            }
        }
        download(OWNER_B).andExpect { status { isNoContent() } }
    }

    @Test
    fun `a school without a logo gets 204`() {
        download(OWNER).andExpect { status { isNoContent() } }
    }

    @Test
    fun `a teacher cannot save or remove the logo`() {
        upload(TEACHER, "image/png", png).andExpect { status { isForbidden() } }
        mockMvc.delete("/school/logo") { header("Authorization", "Bearer ${token(sub = TEACHER)}") }
            .andExpect { status { isForbidden() } }
        upload(OTHER_TEACHER, "image/png", png).andExpect { status { isForbidden() } }
    }

    @Test
    fun `each administrator changes only their own school's logo`() {
        upload(OWNER, "image/png", png).andExpect { status { isNoContent() } }
        upload(OWNER_B, "image/png", byteArrayOf(0x89.toByte(), 0x50, 0x4E, 0x47, 9)).andExpect { status { isNoContent() } }
        download(OWNER).andExpect { content { bytes(png) } }
        mockMvc.delete("/school/logo") { header("Authorization", "Bearer ${token(sub = OWNER_B)}") }
            .andExpect { status { isNoContent() } }
        download(OWNER).andExpect { status { isOk() } }
        download(OWNER_B).andExpect { status { isNoContent() } }
    }

    @Test
    fun `the administrator removes the logo`() {
        upload(OWNER, "image/png", png)
        mockMvc.delete("/school/logo") { header("Authorization", "Bearer ${token(sub = OWNER)}") }
            .andExpect { status { isNoContent() } }
        download(OWNER).andExpect { status { isNoContent() } }
    }

    @Test
    fun `a file that is not a PNG, JPEG or WebP image gets 400 with a message`() {
        upload(OWNER, "image/gif", png).andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Use um logo em PNG, JPEG ou WebP.") }
        }
        upload(OWNER, "image/png", "not an image".toByteArray()).andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("Use um logo em PNG, JPEG ou WebP.") }
        }
        upload(OWNER, "text/html", "<script>".toByteArray()).andExpect { status { isBadRequest() } }
    }

    @Test
    fun `an empty or too large logo gets 400 with a message`() {
        upload(OWNER, "image/png", ByteArray(0)).andExpect { status { isBadRequest() } }
        upload(OWNER, "image/png", png + ByteArray(256 * 1024)).andExpect {
            status { isBadRequest() }
            jsonPath("$.message") { value("O logo pode ter até 256 KB.") }
        }
    }

    @Test
    fun `without a token it gets 401`() {
        mockMvc.get("/school/logo").andExpect { status { isUnauthorized() } }
        mockMvc.put("/school/logo") { content = png }.andExpect { status { isUnauthorized() } }
    }
}
