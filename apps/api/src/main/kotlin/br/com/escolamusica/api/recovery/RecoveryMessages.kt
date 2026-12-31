package br.com.escolamusica.api.recovery

import br.com.escolamusica.api.shared.email.EmailMessage

object RecoveryMessages {
    const val RESET_MINUTES = 60L
    const val CONFIRM_HOURS = 24L

    fun reset(to: String, name: String?, link: String) = EmailMessage(
        to = to,
        subject = "Criar uma nova senha na Educação Musical",
        text = """
            |${greeting(name)}
            |
            |Para criar uma nova senha, abra o link abaixo:
            |$link
            |
            |O link vale por 1 hora e só funciona uma vez. Se você não pediu, pode ignorar este e-mail: nada muda na sua conta.
            |
        """.trimMargin(),
    )

    fun confirm(to: String, name: String?, link: String) = EmailMessage(
        to = to,
        subject = "Confirme o seu e-mail na Educação Musical",
        text = """
            |${greeting(name)}
            |
            |Para usar este e-mail na sua conta e receber o link de "Esqueci a senha", abra o link abaixo e toque em "Confirmar e-mail":
            |$link
            |
            |O link vale por 24 horas. Se você não cadastrou este e-mail, pode ignorar esta mensagem.
            |
        """.trimMargin(),
    )

    fun changeEmail(to: String, name: String?, link: String) = EmailMessage(
        to = to,
        subject = "Confirme o novo e-mail de entrada na Educação Musical",
        text = """
            |${greeting(name)}
            |
            |Para passar a entrar com este e-mail, abra o link abaixo e toque em "Confirmar e-mail":
            |$link
            |
            |O link vale por 24 horas. Até lá, você continua entrando com o e-mail de antes. Se você não pediu esta mudança, pode ignorar esta mensagem.
            |
        """.trimMargin(),
    )

    private fun greeting(name: String?) = if (name.isNullOrBlank()) "Olá!" else "Olá, ${name.trim().substringBefore(' ')}!"
}
