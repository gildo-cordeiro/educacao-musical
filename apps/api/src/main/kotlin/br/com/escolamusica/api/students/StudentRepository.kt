package br.com.escolamusica.api.students

import br.com.escolamusica.api.shared.database.UserSql
import org.springframework.stereotype.Repository
import java.sql.ResultSet
import java.time.LocalDate

@Repository
class StudentRepository {

    fun listForOwner(sql: UserSql, schoolId: Long): List<Student> =
        sql.sql("$OWNER_SELECT where s.school_id = :school order by s.name")
            .param("school", schoolId)
            .query { rs, _ -> rs.toStudent(withCpf = true) }
            .list()

    fun listForTeacher(sql: UserSql, schoolId: Long): List<Student> =
        sql.sql("$TEACHER_SELECT where s.school_id = :school order by s.name")
            .param("school", schoolId)
            .query { rs, _ -> rs.toStudent(withCpf = false) }
            .list()

    fun findForOwner(sql: UserSql, schoolId: Long, id: Long): Student? =
        sql.sql("$OWNER_SELECT where s.id = :id and s.school_id = :school")
            .param("id", id)
            .param("school", schoolId)
            .query { rs, _ -> rs.toStudent(withCpf = true) }
            .optional()
            .orElse(null)

    fun findForTeacher(sql: UserSql, schoolId: Long, id: Long): Student? =
        sql.sql("$TEACHER_SELECT where s.id = :id and s.school_id = :school")
            .param("id", id)
            .param("school", schoolId)
            .query { rs, _ -> rs.toStudent(withCpf = false) }
            .optional()
            .orElse(null)

    fun guardianIdOf(sql: UserSql, schoolId: Long, studentId: Long): Long? =
        sql.sql("select guardian_id from students where id = :id and school_id = :school for update")
            .param("id", studentId)
            .param("school", schoolId)
            .query { rs, _ -> rs.getObject("guardian_id") as Long? }
            .optional()
            .orElse(null)

    fun studentExists(sql: UserSql, schoolId: Long, id: Long): Boolean =
        sql.sql("select exists (select 1 from students where id = :id and school_id = :school)")
            .param("id", id)
            .param("school", schoolId)
            .query(Boolean::class.java)
            .single()

    fun insertGuardian(sql: UserSql, guardian: SaveGuardian): Long =
        sql.sql("insert into guardians (name, phone, cpf) values (:name, :phone, :cpf) returning id")
            .param("name", guardian.name)
            .param("phone", guardian.phone)
            .param("cpf", guardian.cpf)
            .query(Long::class.java)
            .single()

    fun updateGuardian(sql: UserSql, schoolId: Long, id: Long, guardian: SaveGuardian) {
        sql.sql("update guardians set name = :name, phone = :phone, cpf = :cpf where id = :id and school_id = :school")
            .param("name", guardian.name)
            .param("phone", guardian.phone)
            .param("cpf", guardian.cpf)
            .param("id", id)
            .param("school", schoolId)
            .update()
    }

    fun insert(sql: UserSql, student: SaveStudent, guardianId: Long?): Long =
        sql.sql(
            """
            insert into students (name, birth_date, phone, instagram, special_needs, guardian_id, active)
            values (:name, :birth, :phone, :instagram, :needs, :guardian, :active)
            returning id
            """,
        )
            .bindStudent(student, guardianId)
            .query(Long::class.java)
            .single()

    fun update(sql: UserSql, schoolId: Long, id: Long, student: SaveStudent, guardianId: Long?) {
        sql.sql(
            """
            update students set name = :name, birth_date = :birth, phone = :phone, instagram = :instagram,
                   special_needs = :needs, guardian_id = :guardian, active = :active
             where id = :id and school_id = :school
            """,
        )
            .bindStudent(student, guardianId)
            .param("id", id)
            .param("school", schoolId)
            .update()
    }

    fun delete(sql: UserSql, schoolId: Long, id: Long) {
        sql.sql("delete from students where id = :id and school_id = :school")
            .param("id", id)
            .param("school", schoolId)
            .update()
    }

    private fun org.springframework.jdbc.core.simple.JdbcClient.StatementSpec.bindStudent(student: SaveStudent, guardianId: Long?) =
        param("name", student.name)
            .param("birth", student.birthDate)
            .param("phone", student.phone)
            .param("instagram", student.instagram)
            .param("needs", student.specialNeeds)
            .param("guardian", guardianId)
            .param("active", student.active)

    private fun ResultSet.toStudent(withCpf: Boolean): Student {
        val guardianId = getObject("guardian_id") as Long?
        return Student(
            id = getLong("id"),
            name = getString("name"),
            birthDate = getObject("birth_date", LocalDate::class.java),
            phone = getString("phone"),
            instagram = getString("instagram"),
            specialNeeds = getString("special_needs"),
            active = getBoolean("active"),
            guardian = guardianId?.let {
                Guardian(it, getString("guardian_name"), getString("guardian_phone"), if (withCpf) getString("guardian_cpf") else null)
            },
        )
    }

    private companion object {
        const val OWNER_SELECT = """
            select s.id, s.name, s.birth_date, s.phone, s.instagram, s.special_needs, s.active, s.guardian_id,
                   g.name as guardian_name, g.phone as guardian_phone, g.cpf as guardian_cpf
              from students s left join guardians g on g.id = s.guardian_id
        """
        const val TEACHER_SELECT = """
            select s.id, s.name, s.birth_date, s.phone, s.instagram, s.special_needs, s.active, s.guardian_id,
                   g.name as guardian_name, g.phone as guardian_phone, null::text as guardian_cpf
              from students s left join teacher_guardians g on g.id = s.guardian_id
        """
    }
}
