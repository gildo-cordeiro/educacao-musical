package br.com.escolamusica.api.permissions

import br.com.escolamusica.api.shared.database.UserSql
import br.com.escolamusica.api.shared.database.teacherPermissionOverrides
import br.com.escolamusica.api.shared.security.Permission
import org.springframework.stereotype.Repository

@Repository
class PermissionRepository {

    fun overrides(sql: UserSql, schoolId: Long): Map<Permission, Boolean> = sql.teacherPermissionOverrides(schoolId)

    fun save(sql: UserSql, schoolId: Long, permission: Permission, enabled: Boolean) {
        sql.sql(
            """
            insert into teacher_permissions (school_id, permission, enabled) values (:school, :permission, :enabled)
            on conflict (school_id, permission) do update set enabled = excluded.enabled, updated_at = now()
            """,
        )
            .param("school", schoolId)
            .param("permission", permission.key)
            .param("enabled", enabled)
            .update()
    }
}
