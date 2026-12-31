package br.com.escolamusica.api.shared.email

data class EmailMessage(val to: String, val subject: String, val text: String)

interface EmailSender {
    val configured: Boolean

    fun send(message: EmailMessage)
}
