package br.com.escolamusica.api.schools

import br.com.escolamusica.api.shared.database.ServiceDatabase
import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.database.UserSql
import br.com.escolamusica.api.shared.security.Caller
import br.com.escolamusica.api.shared.security.Permission
import br.com.escolamusica.api.shared.security.UserToken
import br.com.escolamusica.api.shared.web.BadRequestException
import br.com.escolamusica.api.shared.web.ConflictException
import br.com.escolamusica.api.shared.web.NotFoundException
import org.springframework.dao.DuplicateKeyException
import org.springframework.stereotype.Service
import java.math.BigDecimal

@Service
class SchoolService(
    private val db: UserDatabase,
    private val service: ServiceDatabase,
    private val repository: SchoolRepository,
) {
    fun create(token: UserToken, name: String, typedCnpj: String): NewSchool {
        if (!Cnpj.isValid(typedCnpj)) throw BadRequestException("CNPJ inválido. Confira os 14 números.")
        db.asUser(token) { sql ->
            if (repository.hasAnyRole(sql)) throw ConflictException("Seu login já pertence a uma escola.")
        }
        val cnpj = Cnpj.digitsOf(typedCnpj)
        val id = try {
            service.run { sql -> repository.create(sql, token.userId, name, cnpj) }
        } catch (e: DuplicateKeyException) {
            throw ConflictException("Já existe uma escola com este CNPJ.")
        }
        return NewSchool(id, name, cnpj)
    }

    fun settings(token: UserToken): SchoolSettings = db.asUser(token) { sql ->
        val caller = requireEdit(sql)
        val found = repository.find(sql, caller.schoolId) ?: throw NotFoundException("Escola não encontrada.")
        if (caller.isOwner) found else found.withoutOwnerFigures()
    }

    fun update(token: UserToken, settings: SchoolSettings): SchoolSettings {
        val access = db.asUser(token) { sql ->
            val caller = requireEdit(sql)
            SchoolAccess(caller.schoolId, caller.isOwner, if (caller.isOwner) null else repository.find(sql, caller.schoolId))
        }
        val saved = if (access.isOwner) {
            if (!Cnpj.isValid(settings.cnpj.orEmpty())) throw BadRequestException("CNPJ inválido. Confira os 14 números.")
            settings.copy(id = access.schoolId, cnpj = Cnpj.digitsOf(settings.cnpj.orEmpty()))
        } else {
            val current = access.current ?: throw NotFoundException("Escola não encontrada.")
            current.copy(name = settings.name, city = settings.city, phone = settings.phone, accentColor = settings.accentColor)
        }
        try {
            service.run { sql -> repository.update(sql, access.schoolId, saved) }
        } catch (e: DuplicateKeyException) {
            throw ConflictException("Já existe uma escola com este CNPJ.")
        }
        return if (access.isOwner) saved else saved.withoutOwnerFigures()
    }

    fun logo(token: UserToken): SchoolLogo? = db.asUser(token) { sql ->
        repository.findLogo(sql, sql.caller.schoolId)
    }

    fun saveLogo(token: UserToken, contentType: String?, bytes: ByteArray) {
        val type = contentType?.substringBefore(';')?.trim()?.lowercase()
        if (bytes.isEmpty()) throw BadRequestException("Escolha uma imagem para o logo.")
        if (bytes.size > MAX_LOGO_BYTES) throw BadRequestException("O logo pode ter até 256 KB.")
        if (type == null || type !in LOGO_SIGNATURES || !LOGO_SIGNATURES.getValue(type)(bytes)) {
            throw BadRequestException("Use um logo em PNG, JPEG ou WebP.")
        }
        val schoolId = db.asUser(token) { sql -> requireEdit(sql).schoolId }
        service.run { sql -> repository.saveLogo(sql, schoolId, SchoolLogo(type, bytes)) }
    }

    fun removeLogo(token: UserToken) {
        val schoolId = db.asUser(token) { sql -> requireEdit(sql).schoolId }
        service.run { sql -> repository.saveLogo(sql, schoolId, null) }
    }

    private class SchoolAccess(val schoolId: Long, val isOwner: Boolean, val current: SchoolSettings?)

    private fun SchoolSettings.withoutOwnerFigures() = copy(pixKey = null, defaultPayoutPercentage = BigDecimal.ZERO)

    private fun requireEdit(sql: UserSql): Caller {
        val caller = sql.caller
        if (!caller.isOwner) sql.permissions.require(Permission.SCHOOL_EDIT)
        return caller
    }

    private companion object {
        const val MAX_LOGO_BYTES = 256 * 1024

        val LOGO_SIGNATURES: Map<String, (ByteArray) -> Boolean> = mapOf(
            "image/png" to { b -> b.startsWith(byteArrayOf(0x89.toByte(), 0x50, 0x4E, 0x47)) },
            "image/jpeg" to { b -> b.startsWith(byteArrayOf(0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte())) },
            "image/webp" to { b -> b.startsWith("RIFF".toByteArray()) && b.size > 12 && String(b, 8, 4, Charsets.US_ASCII) == "WEBP" },
        )

        fun ByteArray.startsWith(prefix: ByteArray) = size >= prefix.size && prefix.indices.all { this[it] == prefix[it] }
    }
}
