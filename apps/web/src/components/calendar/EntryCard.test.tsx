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
  teacherId: 4, teacherName: 'Rodrigo', makeupForDate: null, movedFromDate: null, movedToDate: null,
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
    onMove: vi.fn(),
    onUndoMove: vi.fn(async () => null),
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

  it('lets a teacher cancel and move only the lessons the admin allows, and record only their own', () => {
    const own = render(<EntryCard entry={lessonEntry()} today="2026-12-30" isOwner={false} canCancel canMove={false} canMoveOthers ownTeacherId={4} {...actions()} />)
    expect(screen.getByRole('button', { name: 'Cancelar só esta aula' })).toBeTruthy()
    expect(screen.queryByRole('button', { name: 'Mover só esta aula' })).toBeNull()
    own.unmount()
    render(<EntryCard entry={lessonEntry({ date: '2027-01-06' })} today="2026-12-30" isOwner={false} canCancel canMove={false} canMoveOthers ownTeacherId={9} {...actions()} />)
    expect(screen.queryByRole('button', { name: 'Cancelar só esta aula' })).toBeNull()
    expect(screen.queryByRole('button', { name: 'Registrar aula' })).toBeNull()
    expect(screen.getByRole('button', { name: 'Mover só esta aula' })).toBeTruthy()
  })

  it('offers the weekly edit only on the slots the teacher may edit', () => {
    const editable = render(<EntryCard entry={lessonEntry()} today="2026-12-30" isOwner={false} canEditSlot={(item) => item.teacherId === 4} {...actions()} />)
    expect(screen.getByRole('button', { name: 'Editar horário fixo' })).toBeTruthy()
    editable.unmount()
    render(<EntryCard entry={freeEntry} today="2026-12-30" isOwner={false} canEditSlot={() => false} {...actions()} />)
    expect(screen.queryByRole('button', { name: 'Editar horário' })).toBeNull()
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
  it('hides recording, make-up and moving from a teacher the administrator did not release them to', () => {
    render(<EntryCard entry={lessonEntry({ date: '2099-01-05' })} today="2026-12-30" isOwner={false} canRecord={false} canMove={false} {...actions()} />)
    expect(screen.queryByRole('button', { name: 'Registrar aula' })).toBeNull()
    expect(screen.queryByRole('button', { name: 'Mover só esta aula' })).toBeNull()
    cleanup()
    const pending = lessonEntry({ attendance: [{ studentId: 2, studentName: 'Helena Martins', status: 'absent_makeup', note: null, makeup: null }] })
    render(<EntryCard entry={pending} today="2026-12-30" isOwner={false} canMakeup={false} {...actions()} />)
    expect(screen.queryByRole('button', { name: 'Agendar reposição' })).toBeNull()
  })

  describe('moving a single lesson', () => {
    const future = { date: '2099-01-05' }

    it('offers it to the owner and to the teacher of a lesson that has not happened', () => {
      for (const isOwner of [true, false]) {
        const handlers = actions()
        render(<EntryCard entry={lessonEntry(future)} today="2026-12-30" isOwner={isOwner} {...handlers} />)
        fireEvent.click(screen.getByRole('button', { name: 'Mover só esta aula' }))
        expect(handlers.onMove).toHaveBeenCalledWith(expect.objectContaining({ id: 1 }))
        cleanup()
      }
    })

    it('does not offer it for a lesson that already happened, was recorded, was cancelled or is a make-up', () => {
      const blocked: Partial<Lesson>[] = [
        { date: '2020-01-06' },
        { ...future, attendance: [{ studentId: 2, studentName: 'Helena Martins', status: 'present', note: null, makeup: null }] },
        { ...future, status: 'cancelled' },
        { ...future, report: 'Escalas' },
        { ...future, makeupForDate: '2098-12-29' },
      ]
      for (const overrides of blocked) {
        render(<EntryCard entry={lessonEntry(overrides)} today="2026-12-30" isOwner {...actions()} />)
        expect(screen.queryByRole('button', { name: 'Mover só esta aula' })).toBeNull()
        cleanup()
      }
    })

    it('tells the new place of a moved lesson and undoes it', () => {
      const handlers = actions()
      render(<EntryCard entry={lessonEntry({ ...future, movedFromDate: '2099-01-04' }, null)} today="2026-12-30" isOwner {...handlers} />)
      expect(screen.getByText('Aula movida, só neste dia')).toBeTruthy()
      fireEvent.click(screen.getByRole('button', { name: 'Voltar para o dia original' }))
      expect(handlers.onUndoMove).toHaveBeenCalledWith(expect.objectContaining({ id: 1 }))
    })

    it('shows why undoing failed and keeps the card', async () => {
      const handlers = { ...actions(), onUndoMove: vi.fn(async () => 'A aula movida já foi registrada: não dá para desfazer.') }
      render(<EntryCard entry={lessonEntry({ ...future, movedFromDate: '2099-01-04' }, null)} today="2026-12-30" isOwner {...handlers} />)
      fireEvent.click(screen.getByRole('button', { name: 'Voltar para o dia original' }))
      expect((await screen.findByRole('alert')).textContent).toBe('A aula movida já foi registrada: não dá para desfazer.')
    })

    it('shows the original day of a moved lesson as moved, without recording or cancelling', () => {
      const handlers = actions()
      render(<EntryCard entry={lessonEntry({ ...future, status: 'cancelled', movedToDate: '2099-01-06' })} today="2026-12-30" isOwner {...handlers} />)
      expect(screen.getByText('Aula movida')).toBeTruthy()
      expect(screen.queryByRole('button', { name: 'Registrar aula' })).toBeNull()
      expect(screen.queryByRole('button', { name: 'Reativar aula' })).toBeNull()
      fireEvent.click(screen.getByRole('button', { name: 'Desfazer e manter neste dia' }))
      expect(handlers.onUndoMove).toHaveBeenCalled()
    })
  })

  it('shows a trial class with its result and Interessados actions', () => {
    const handlers = { ...actions(), onTrialResult: vi.fn(), onOpenLeads: vi.fn() }
    const lead = { id: 7, name: 'Paulo Lima', phone: null, instrumentId: 1, instrumentName: 'Violão', teacherId: 4, teacherName: 'Rodrigo', trialClassAt: '2026-12-31T15:00:00-03:00', status: 'scheduled' as const, studentId: null }
    const entry: CalendarEntry = { type: 'trial', key: 'trial-7', date: '2026-12-31', startTime: '15:00', durationMin: 60, lead }
    render(<EntryCard entry={entry} today="2026-12-30" isOwner canTrialResult {...handlers} />)
    expect(screen.getByText('Aula experimental agendada')).toBeTruthy()
    fireEvent.click(screen.getByRole('button', { name: 'Registrar resultado' }))
    expect(handlers.onTrialResult).toHaveBeenCalledWith(lead)
    fireEvent.click(screen.getByRole('button', { name: 'Abrir em Interessados' }))
    expect(handlers.onOpenLeads).toHaveBeenCalled()
  })

  it('does not offer the result to someone who cannot register it', () => {
    const lead = { id: 7, name: 'Paulo Lima', phone: null, instrumentId: null, instrumentName: null, teacherId: null, teacherName: null, trialClassAt: '2026-12-31T15:00:00-03:00', status: 'scheduled' as const, studentId: null }
    const entry: CalendarEntry = { type: 'trial', key: 'trial-7', date: '2026-12-31', startTime: '15:00', durationMin: 60, lead }
    render(<EntryCard entry={entry} today="2026-12-30" isOwner={false} {...actions()} />)
    expect(screen.queryByRole('button', { name: 'Registrar resultado' })).toBeNull()
  })
})
