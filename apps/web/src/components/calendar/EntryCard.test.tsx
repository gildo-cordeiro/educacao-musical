import { cleanup, fireEvent, render, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import type { CalendarEntry } from '../../lib/calendar'
import type { Lesson } from '../../lib/lessons'
import type { Slot } from '../../pages/slotsGateway'
import { EntryCard } from './EntryCard'

afterEach(cleanup)

const slot: Slot = {
  id: 9, teacherId: 4, teacherName: 'Rodrigo', roomId: 1, roomName: 'Sala 1', weekday: 3, startTime: '16:00:00',
  durationMin: 60, kind: 'individual', capacity: 1, active: true, students: [],
}

const lesson: Lesson = {
  id: 1, date: '2026-12-30', startTime: '16:00:00', durationMin: 60, status: 'scheduled', report: null, roomId: 1, roomName: 'Sala 1',
  teacherId: 4, teacherName: 'Rodrigo', makeupForDate: null,
  attendance: [{ studentId: 2, studentName: 'Helena Martins', status: null, note: null, makeup: null }],
}

function lessonEntry(overrides: Partial<Lesson> = {}, withSlot: Slot | null = slot): CalendarEntry {
  const merged = { ...lesson, ...overrides }
  return { type: 'lesson', key: 'l1', date: merged.date, startTime: merged.startTime, durationMin: 60, lesson: merged, slot: withSlot }
}

const freeEntry: CalendarEntry = { type: 'free', key: 'f1', date: '2026-12-31', startTime: '15:00:00', durationMin: 60, slot }

function actions() {
  return {
    onRegister: vi.fn(),
    onMakeup: vi.fn(),
    onCancelLesson: vi.fn(async () => null),
    onEditSlot: vi.fn(),
    onEnroll: vi.fn(),
  }
}

describe('EntryCard', () => {
  it('tells a weekly lesson apart and offers both the single-day and the weekly change to the owner', () => {
    const handlers = actions()
    render(<EntryCard entry={lessonEntry()} today="2026-12-30" isOwner {...handlers} />)
    expect(screen.getByText('Faz parte do horário fixo')).toBeTruthy()
    fireEvent.click(screen.getByRole('button', { name: 'Cancelar só esta aula' }))
    expect(handlers.onCancelLesson).toHaveBeenCalledWith(expect.objectContaining({ id: 1 }), true)
    fireEvent.click(screen.getByRole('button', { name: 'Editar horário fixo' }))
    expect(handlers.onEditSlot).toHaveBeenCalledWith(slot)
  })

  it('does not offer cancelling or editing to a teacher', () => {
    render(<EntryCard entry={lessonEntry()} today="2026-12-30" isOwner={false} {...actions()} />)
    expect(screen.queryByRole('button', { name: 'Cancelar só esta aula' })).toBeNull()
    expect(screen.queryByRole('button', { name: 'Editar horário fixo' })).toBeNull()
    expect(screen.queryByRole('button', { name: 'Matricular aluno aqui' })).toBeNull()
    expect(screen.getByRole('button', { name: 'Registrar aula' })).toBeTruthy()
  })

  it('explains that a make-up lesson is only for its day', () => {
    render(<EntryCard entry={lessonEntry({ makeupForDate: '2026-12-23' }, null)} today="2026-12-30" isOwner {...actions()} />)
    expect(screen.getByText('Aula avulsa, só neste dia')).toBeTruthy()
    expect(screen.queryByRole('button', { name: 'Editar horário fixo' })).toBeNull()
  })

  it('offers to enroll a student and to edit a free slot', () => {
    const handlers = actions()
    render(<EntryCard entry={freeEntry} today="2026-12-30" isOwner {...handlers} />)
    fireEvent.click(screen.getByRole('button', { name: 'Matricular aluno aqui' }))
    expect(handlers.onEnroll).toHaveBeenCalledWith(slot)
    fireEvent.click(screen.getByRole('button', { name: 'Editar horário' }))
    expect(handlers.onEditSlot).toHaveBeenCalledWith(slot)
  })

  it('does not offer enrolling in a deactivated slot', () => {
    render(<EntryCard entry={{ ...freeEntry, slot: { ...slot, active: false } } as CalendarEntry} today="2026-12-30" isOwner {...actions()} />)
    expect(screen.getByText('Horário desativado')).toBeTruthy()
    expect(screen.queryByRole('button', { name: 'Matricular aluno aqui' })).toBeNull()
  })

  it('offers to enroll in a group lesson that still has spots', () => {
    const handlers = actions()
    const group = { ...slot, kind: 'group' as const, capacity: 4, students: [{ enrollmentId: 1, studentId: 2, studentName: 'Helena Martins' }] }
    render(<EntryCard entry={lessonEntry({}, group)} today="2026-12-30" isOwner {...handlers} />)
    expect(screen.getByText(/1 de 4 vagas/)).toBeTruthy()
    fireEvent.click(screen.getByRole('button', { name: 'Matricular aluno aqui' }))
    expect(handlers.onEnroll).toHaveBeenCalledWith(group)
  })
})
