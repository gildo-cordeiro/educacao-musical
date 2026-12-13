package br.com.escolamusica.api.shared.security

import br.com.escolamusica.api.shared.web.BadRequestException
import org.springframework.core.MethodParameter
import org.springframework.security.core.context.SecurityContextHolder
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken
import org.springframework.stereotype.Component
import org.springframework.web.bind.support.WebDataBinderFactory
import org.springframework.web.context.request.NativeWebRequest
import org.springframework.web.method.support.HandlerMethodArgumentResolver
import org.springframework.web.method.support.ModelAndViewContainer

@Component
class UserTokenArgumentResolver : HandlerMethodArgumentResolver {

    override fun supportsParameter(parameter: MethodParameter) = parameter.parameterType == UserToken::class.java

    override fun resolveArgument(
        parameter: MethodParameter,
        mavContainer: ModelAndViewContainer?,
        webRequest: NativeWebRequest,
        binderFactory: WebDataBinderFactory?,
    ): UserToken {
        val authentication = SecurityContextHolder.getContext().authentication
        check(authentication is JwtAuthenticationToken) { "endpoint without a checked token" }
        val header = webRequest.getHeader(UserToken.ROLE_HEADER)?.trim()?.takeIf { it.isNotEmpty() }
        val role = header?.let { Role.parse(it) ?: throw BadRequestException(UNKNOWN_ROLE) }
        return UserToken.from(authentication.token, role)
    }

    companion object {
        const val UNKNOWN_ROLE = "Perfil desconhecido. Saia e entre de novo no app."
    }
}
