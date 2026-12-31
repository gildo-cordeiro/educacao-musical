package br.com.escolamusica.api.lessons

import java.time.LocalDate
import java.time.LocalTime

data class LessonRecord(
    val id: Long,
    val date: LocalDate,
    val startTime: LocalTime,
    val durationMin: Int,
    val status: String,
    val report: String?,
    val roomId: Long,
    val roomName: String,
    val teacherId: Long,
    val teacherName: String,
    val makeupForDate: LocalDate?,
    val movedFromDate: LocalDate?,
    val movedToDate: LocalDate?,
)

data class AttendanceRecord(
    val lessonId: Long,
    val studentId: Long,
    val studentName: String,
    val status: String?,
    val note: String?,
    val makeup: MakeupRecord?,
)

data class MakeupRecord(val lessonId: Long, val date: LocalDate, val startTime: LocalTime, val roomId: Long)

data class HolidayRecord(val date: LocalDate, val name: String?)

data class LessonDetails(val lesson: LessonRecord, val attendance: List<AttendanceRecord>)

data class LessonsOfPeriod(val lessons: List<LessonDetails>, val holidays: List<HolidayRecord>)

data class AttendanceMark(val studentId: Long, val status: String?, val note: String?)

data class MovableLesson(
    val id: Long,
    val date: LocalDate,
    val startTime: LocalTime,
    val durationMin: Int,
    val status: String,
    val roomId: Long,
    val teacherId: Long,
    val isMakeup: Boolean,
    val movedFromId: Long?,
    val registered: Boolean,
)

data class TimeSlot(val date: LocalDate, val startTime: LocalTime, val durationMin: Int)

data class MovePair(val originalId: Long, val movedId: Long)

data class MoveCommand(val date: LocalDate, val startTime: LocalTime, val roomId: Long)

data class MakeupCommand(val studentId: Long, val date: LocalDate, val startTime: LocalTime, val roomId: Long)
