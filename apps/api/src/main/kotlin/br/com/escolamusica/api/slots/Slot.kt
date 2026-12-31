package br.com.escolamusica.api.slots

import java.time.LocalTime

enum class SlotKind(val value: String) {
    INDIVIDUAL("individual"),
    GROUP("group"),
}

data class SaveSlot(
    val teacherId: Long,
    val roomId: Long,
    val weekday: Int,
    val startTime: LocalTime,
    val durationMin: Int?,
    val kind: SlotKind,
    val capacity: Int,
    val active: Boolean,
)

data class SlotRecord(
    val id: Long,
    val teacherId: Long,
    val roomId: Long,
    val weekday: Int,
    val startTime: LocalTime,
    val durationMin: Int,
    val capacity: Int,
    val active: Boolean,
)

data class BookedSpan(val startTime: LocalTime, val durationMin: Int)

data class SlotRow(
    val id: Long,
    val teacherId: Long,
    val teacherName: String,
    val roomId: Long,
    val roomName: String,
    val weekday: Int,
    val startTime: LocalTime,
    val durationMin: Int,
    val kind: SlotKind,
    val capacity: Int,
    val active: Boolean,
)

data class SlotStudent(val enrollmentId: Long, val studentId: Long, val studentName: String, val instrumentName: String)

data class SlotDetails(val row: SlotRow, val students: List<SlotStudent>)
