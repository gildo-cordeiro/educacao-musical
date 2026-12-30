import { describe, expect, it } from 'vitest'
import type { StudentLesson } from '../pages/studentsGateway'
import { lessonOutcome, lessonText } from './studentHistory'

const base: StudentLesson = {
  lessonId: 1,
  date: '2026-12-28',
  startTime: '16:00:00',
  lessonStatus: 'held',
  report: null,
  teacherName: 'Rodrigo Mendes',
  attendance: 'present',
  note: null,
}

describe('lessonOutcome', () => {
  it('names each attendance', () => {
    expect(lessonOutcome(base)).toEqual({ label: 'Presente', variant: 'success' })
    expect(lessonOutcome({ ...base, attendance: 'absent' })).toEqual({ label: 'Faltou', variant: 'danger' })
    expect(lessonOutcome({ ...base, attendance: 'absent_makeup' }).label).toBe('Faltou, com reposição')
  })

  it('falls back to the lesson when nobody marked the student', () => {
    expect(lessonOutcome({ ...base, attendance: null, lessonStatus: 'cancelled' }).label).toBe('Cancelada')
    expect(lessonOutcome({ ...base, attendance: null }).label).toBe('Sem registro')
  })
})

describe('lessonText', () => {
  it('joins the report and the note, skipping blanks', () => {
    expect(lessonText({ ...base, report: 'Escala de dó', note: 'Chegou atrasado' })).toBe('Escala de dó · Chegou atrasado')
    expect(lessonText({ ...base, report: '  ', note: 'Só a nota' })).toBe('Só a nota')
    expect(lessonText(base)).toBeNull()
  })
})
