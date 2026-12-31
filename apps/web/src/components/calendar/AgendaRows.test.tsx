import { cleanup, render, screen } from '@testing-library/react'
import { afterEach, describe, expect, it } from 'vitest'
import type { CalendarEntry } from '../../lib/calendar'
import type { Lesson } from '../../lib/lessons'
import { AgendaRows } from './AgendaRows'

afterEach(cleanup)

const lesson: Lesson = {
  id: 1, date: '2099-01-05', startTime: '16:00:00', durationMin: 60, status: 'scheduled', report: null, roomId: 1, roomName: 'Sala 1',
  teacherId: 4, teacherName: 'Rodrigo', makeupForDate: null, movedFromDate: null, movedToDate: null,
  attendance: [{ studentId: 2, studentName: 'Helena Martins', status: null, note: null, makeup: null }],
}

function rows(overrides: Partial<Lesson>) {
  const merged = { ...lesson, ...overrides }
  const entry: CalendarEntry = { type: 'lesson', key: 'l1', date: merged.date, startTime: merged.startTime, durationMin: 60, lesson: merged, slot: null }
  render(<AgendaRows entries={[entry]} today="2026-12-30" selectedKey={null} onSelect={() => {}} renderCard={() => null} />)
}

describe('AgendaRows', () => {
  it('marks the lesson that came from another day', () => {
    rows({ movedFromDate: '2099-01-04' })
    expect(screen.getByText('Movida')).toBeTruthy()
  })

  it('marks the day a lesson left with the day it went to', () => {
    rows({ status: 'cancelled', movedToDate: '2099-01-06' })
    expect(screen.getByText('Movida para 06/01')).toBeTruthy()
  })

  it('lists a trial class between the lessons with its own badge', () => {
    const lead = { id: 7, name: 'Paulo Lima', phone: null, instrumentId: 1, instrumentName: 'Violão', teacherId: 4, teacherName: 'Rodrigo', trialClassAt: '2099-01-05T15:00:00-03:00', status: 'scheduled' as const, studentId: null }
    const entry: CalendarEntry = { type: 'trial', key: 'trial-7', date: '2099-01-05', startTime: '15:00', durationMin: 60, lead }
    render(<AgendaRows entries={[entry]} today="2026-12-30" selectedKey={null} onSelect={() => {}} renderCard={() => null} />)
    expect(screen.getByText('Aula experimental · Paulo Lima')).toBeTruthy()
    expect(screen.getByText('Experimental')).toBeTruthy()
  })
})
