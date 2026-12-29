package br.com.escolamusica.api.lessons

import br.com.escolamusica.api.shared.database.ServiceDatabase
import br.com.escolamusica.api.shared.database.UserDatabase
import br.com.escolamusica.api.shared.security.UserToken
import org.springframework.stereotype.Service
import java.time.Clock
import java.time.LocalDate

@Service
class LessonService(
    private val db: UserDatabase,
    private val service: ServiceDatabase,
    private val repository: LessonRepository,
    private val clock: Clock,
) {
    fun generate(token: UserToken, date: LocalDate): Int {
        val schoolId = db.asUser(token) { it.caller.schoolId }
        return service.run { sql ->
            val created = repository.insertMissing(sql, schoolId, date)
            if (!date.isBefore(LocalDate.now(clock))) {
                repository.deleteUnmarkedAttendanceOfLeavers(sql, schoolId, date)
                repository.deleteUntouchedWithoutStudents(sql, schoolId, date)
            }
            repository.insertMissingAttendance(sql, schoolId, date)
            created
        }
    }
}
