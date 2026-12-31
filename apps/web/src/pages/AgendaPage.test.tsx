import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { MemoryRouter } from 'react-router'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { todayIso } from '../lib/months'
import { AgendaPage } from './AgendaPage'

const auth = vi.hoisted(() => ({ value: {} as unknown }))
vi.mock('../auth/AuthProvider', () => ({ useAuth: () => auth.value }))

afterEach(cleanup)

function weekdayOf(iso: string): number {
  return new Date(`${iso}T12:00:00`).getDay()
}

function fakeApi(posted: unknown[] = [], putted: unknown[] = []) {
  const today = todayIso()
  const weekday = weekdayOf(today)
  const slots = [
    {
      id: 1, teacherId: 4, teacherName: 'Rodrigo', roomId: 1, roomName: 'Sala 1', weekday, startTime: '16:00:00', durationMin: 60,
      kind: 'individual', capacity: 1, active: true, students: [{ enrollmentId: 1, studentId: 2, studentName: 'Helena Martins' }],
    },
    {
      id: 2, teacherId: 4, teacherName: 'Rodrigo', roomId: 1, roomName: 'Sala 1', weekday, startTime: '09:00:00', durationMin: 60,
      kind: 'individual', capacity: 1, active: true, students: [],
    },
  ]
  const lesson = {
    id: 10, date: today, startTime: '16:00:00', durationMin: 60, status: 'scheduled', report: null, roomId: 1, roomName: 'Sala 1', teacherId: 4,
    teacherName: 'Rodrigo', makeupForDate: null, movedFromDate: null, movedToDate: null, attendance: [{ studentId: 2, studentName: 'Helena Martins', status: null, note: null, makeup: null }],
  }
  return {
    get: async (path: string) => {
      if (path.startsWith('/lessons?')) {
        const query = new URLSearchParams(path.split('?')[1])
        const inRange = today >= query.get('from')! && today <= query.get('to')!
        return { lessons: inRange ? [lesson] : [], holidays: [] }
      }
      if (path === '/slots') return { slots }
      if (path === '/rooms') return { rooms: [{ id: 1, name: 'Sala 1' }] }
      if (path === '/teachers') return { teachers: [{ id: 4, name: 'Rodrigo', active: true, instruments: [] }] }
      if (path === '/leads') {
        return {
          leads: [{ id: 7, name: 'Paulo Lima', phone: null, instrumentId: 1, instrumentName: 'Violão', teacherId: 4, teacherName: 'Rodrigo', trialClassAt: `${today}T11:00:00-03:00`, status: 'scheduled', studentId: null }],
        }
      }
      throw new Error(`unexpected ${path}`)
    },
    post: async (path: string, body: unknown) => {
      posted.push([path, body])
      return { id: 3 }
    },
    put: async (path: string, body: unknown) => {
      putted.push([path, body])
      return {}
    },
    delete: async () => ({}),
  }
}

function show(role: 'owner' | 'teacher', posted: unknown[] = [], putted: unknown[] = [], denied: string[] = []) {
  auth.value = { api: fakeApi(posted, putted), profile: { name: 'Gildo' }, activeRole: role, can: (permission: string) => !denied.includes(permission) && (role === 'owner' || !['lessons_cancel', 'slots_manage'].includes(permission)) }
  render(
    <MemoryRouter>
      <AgendaPage />
    </MemoryRouter>,
  )
}

describe('AgendaPage', () => {
  it('shows the weekly lesson and the free slot, and opens a card with the fixed-slot explanation', async () => {
    show('owner')
    const block = await screen.findByRole('button', { name: /Helena Martins.*16:00/ })
    expect(screen.getByRole('button', { name: /Livre.*09:00/ })).toBeTruthy()
    fireEvent.click(block)
    expect(await screen.findByText('Faz parte do horário fixo')).toBeTruthy()
    expect(screen.getByRole('button', { name: 'Cancelar só esta aula' })).toBeTruthy()
    expect(screen.getByRole('button', { name: 'Editar horário fixo' })).toBeTruthy()
  })

  it('lets the owner create a weekly slot from the toolbar', async () => {
    const posted: unknown[] = []
    show('owner', posted)
    await screen.findByRole('button', { name: /Helena Martins/ })
    fireEvent.click(screen.getAllByRole('button', { name: 'Novo horário' }).at(0)!)
    fireEvent.change(await screen.findByLabelText('Professor *'), { target: { value: '4' } })
    fireEvent.change(screen.getByLabelText('Sala *'), { target: { value: '1' } })
    fireEvent.click(screen.getByRole('button', { name: 'Salvar' }))
    await waitFor(() => expect(posted).toHaveLength(1))
    expect((posted[0] as [string, unknown])[0]).toBe('/slots')
  })

  it('hides the slot creation and the weekly edit from a teacher', async () => {
    show('teacher')
    const block = await screen.findByRole('button', { name: /Helena Martins.*16:00/ })
    expect(screen.queryAllByRole('button', { name: 'Novo horário' })).toHaveLength(0)
    fireEvent.click(block)
    expect(await screen.findByText('Faz parte do horário fixo')).toBeTruthy()
    expect(screen.queryByRole('button', { name: 'Editar horário fixo' })).toBeNull()
    expect(screen.queryByRole('button', { name: 'Cancelar só esta aula' })).toBeNull()
  })

  it('does not open the new-slot form when the click is inside the lesson card', async () => {
    show('owner')
    fireEvent.click(await screen.findByRole('button', { name: /Helena Martins.*16:00/ }))
    fireEvent.click(await screen.findByText('Faz parte do horário fixo'))
    expect(screen.queryByText('Um horário que se repete toda semana.')).toBeNull()
  })

  it('shows a scheduled trial class on the calendar and lets the owner register its result', async () => {
    const putted: unknown[] = []
    show('owner', [], putted)
    fireEvent.click(await screen.findByRole('button', { name: /Paulo L\..*Experimental/ }))
    fireEvent.click(await screen.findByRole('button', { name: 'Registrar resultado' }))
    fireEvent.click(await screen.findByRole('button', { name: 'Compareceu' }))
    await waitFor(() => expect(putted).toEqual([['/leads/7/status', { status: 'attended' }]]))
  })

  it('does not ask for the leads of someone who cannot see trial classes', async () => {
    show('teacher', [], [], ['trial_result', 'leads_manage'])
    await screen.findByRole('button', { name: /Helena Martins.*16:00/ })
    expect(screen.queryByRole('button', { name: /Paulo L\./ })).toBeNull()
  })
})
