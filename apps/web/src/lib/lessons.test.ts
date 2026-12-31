import { describe, expect, it } from 'vitest'
import {
  addDays,
  blockedReason,
  endTime,
  lessonSituation,
  longDate,
  pendingMakeups,
  unmarkedWarning,
  weekDays,
  weekStart,
  weekTitle,
  type AttendanceRow,
  type Lesson,
} from './lessons'

function row(studentId: number, status: AttendanceRow['status'], makeup: AttendanceRow['makeup'] = null): AttendanceRow {
  return { studentId, studentName: `Aluno ${studentId}`, status, note: null, makeup }
}

function lesson(attendance: AttendanceRow[], overrides: Partial<Lesson> = {}): Lesson {
  return {
    id: 1,
    date: '2026-12-30',
    startTime: '14:00:00',
    durationMin: 50,
    status: 'scheduled',
    report: null,
    roomId: 1,
    roomName: 'Sala 1',
    teacherId: 1,
    teacherName: 'Rodrigo',
    makeupForDate: null, movedFromDate: null, movedToDate: null,
    attendance,
    ...overrides,
  }
}

describe('dates', () => {
  it('moves across months and years', () => {
    expect(addDays('2026-12-30', 3)).toBe('2027-01-02')
    expect(addDays('2027-03-01', -1)).toBe('2027-02-28')
  })

  it('starts the week on Monday, also from a Sunday', () => {
    expect(weekStart('2026-12-30')).toBe('2026-12-28')
    expect(weekStart('2027-01-03')).toBe('2026-12-28')
    expect(weekStart('2026-12-28')).toBe('2026-12-28')
    expect(weekDays('2026-12-30')).toHaveLength(7)
    expect(weekTitle('2026-12-30')).toBe('28/12 a 03/01')
  })

  it('writes the long date in Portuguese', () => {
    expect(longDate('2026-12-30')).toBe('Quarta-feira 30 de dezembro de 2026')
  })

  it('adds the duration to the start time', () => {
    expect(endTime('14:00:00', 50)).toBe('14:50')
    expect(endTime('23:30:00', 60)).toBe('00:30')
  })
})

describe('lessonSituation', () => {
  const today = '2026-12-30'

  it('waits for a future lesson and asks to record a past one', () => {
    expect(lessonSituation(lesson([row(1, null)], { date: '2026-12-31' }), today).label).toBe('Agendada')
    expect(lessonSituation(lesson([row(1, null)]), today).label).toBe('A registrar')
  })

  it('sums up the attendance', () => {
    expect(lessonSituation(lesson([row(1, 'present'), row(2, 'present')]), today).label).toBe('Presente')
    expect(lessonSituation(lesson([row(1, 'absent'), row(2, 'absent_makeup')]), today).label).toBe('Faltou')
    expect(lessonSituation(lesson([row(1, 'present'), row(2, 'absent')]), today).label).toBe('Presença parcial')
  })

  it('shows a cancelled lesson as cancelled', () => {
    expect(lessonSituation(lesson([row(1, 'present')], { status: 'cancelled' }), today).label).toBe('Cancelada')
  })
})

describe('makeups and blocks', () => {
  it('lists the missed students still without a makeup', () => {
    const makeup = { lessonId: 9, date: '2027-01-05', startTime: '09:00:00', roomId: 1 }
    const pending = pendingMakeups(lesson([row(1, 'absent_makeup'), row(2, 'absent_makeup', makeup), row(3, 'absent')]))
    expect(pending.map((item) => item.studentId)).toEqual([1])
  })

  it('blocks attendance on cancelled lessons, holidays and future days', () => {
    const today = '2026-12-30'
    expect(blockedReason(lesson([], { status: 'cancelled' }), undefined, today)).toContain('cancelada')
    expect(blockedReason(lesson([]), { date: today, name: null }, today)).toContain('Feriado')
    expect(blockedReason(lesson([], { date: '2026-12-31' }), undefined, today)).toContain('a partir do dia')
    expect(blockedReason(lesson([]), undefined, today)).toBeNull()
  })

  it('warns about unmarked students', () => {
    expect(unmarkedWarning([{ status: 'present' }])).toBeNull()
    expect(unmarkedWarning([{ status: null }])).toBe('Falta marcar a presença de 1 aluno.')
    expect(unmarkedWarning([{ status: null }, { status: null }])).toBe('Falta marcar a presença de 2 alunos.')
  })
})
