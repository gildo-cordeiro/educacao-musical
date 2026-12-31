import { cleanup, render, screen, waitFor } from '@testing-library/react'
import { MemoryRouter } from 'react-router'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { HomePage } from './HomePage'
import type { HomeSummary } from './homeGateway'

const auth = vi.hoisted(() => ({ value: {} as unknown }))
vi.mock('../auth/AuthProvider', () => ({ useAuth: () => auth.value }))

afterEach(cleanup)

const owner: HomeSummary = {
  date: '2026-12-30',
  money: { overdue: { count: 3, total: 540 }, dueToday: { count: 2, total: 360 }, payoutsToPay: { count: 1, total: 200 } },
  attention: [{ kind: 'overdue_invoice', title: 'Marina Costa', detail: 'Mensalidade de 12/2026', dueDate: '2026-12-10', daysLate: 20, amount: 270 }],
  lessons: [{ id: 1, startTime: '16:00:00', roomName: 'Sala 2', teacherName: 'Rodrigo Mendes', status: 'scheduled', students: 4 }],
  trials: [{ id: 5, name: 'Paulo Lima', time: '15:00', instrumentName: 'Violão', teacherName: 'Rodrigo Mendes' }],
}

function show(summary: HomeSummary, role: 'owner' | 'teacher') {
  auth.value = { api: { get: async () => summary }, profile: { name: 'Gildo Cordeiro' }, activeRole: role }
  render(
    <MemoryRouter>
      <HomePage />
    </MemoryRouter>,
  )
}

describe('HomePage', () => {
  it('shows the alert, the money cards, the attention list and the agenda to the owner', async () => {
    show(owner, 'owner')
    await screen.findByText('Precisa de atenção')
    expect(screen.getByText('3 mensalidades atrasadas e 2 vencem hoje.')).toBeTruthy()
    expect(screen.getByText('Marina Costa')).toBeTruthy()
    expect(screen.getByText('20 dias')).toBeTruthy()
    expect(screen.getByText('Aula experimental')).toBeTruthy()
    expect(screen.getByText('Aula, 4 alunos')).toBeTruthy()
  })

  it('links the trial lessons notice and rows to the interested people', async () => {
    show(owner, 'owner')
    await screen.findByText('Precisa de atenção')
    expect(screen.getByRole('link', { name: '1 aula experimental' }).getAttribute('href')).toBe('/interessados')
    expect(screen.getByRole('link', { name: /Aula experimental/ }).getAttribute('href')).toBe('/interessados')
  })

  it('does not link the trial notice when there are none', async () => {
    show({ ...owner, trials: [] }, 'owner')
    await screen.findByText('Precisa de atenção')
    expect(screen.queryByRole('link', { name: /aulas? experimentais?/ })).toBeNull()
  })

  it('shows a teacher only the agenda', async () => {
    show({ ...owner, money: null, attention: [] }, 'teacher')
    await waitFor(() => expect(screen.getByText('Hoje')).toBeTruthy())
    expect(screen.queryByText('Precisa de atenção')).toBeNull()
    expect(screen.queryByText('Atrasadas')).toBeNull()
  })

  it('says so when there are no lessons today', async () => {
    show({ ...owner, lessons: [], trials: [] }, 'owner')
    expect(await screen.findByText('Nenhuma aula hoje')).toBeTruthy()
  })

  it('loads again when the role changes', async () => {
    const get = vi.fn(async () => owner)
    auth.value = { api: { get }, profile: { name: 'Gildo Cordeiro' }, activeRole: 'owner' }
    const view = render(
      <MemoryRouter>
        <HomePage />
      </MemoryRouter>,
    )
    await screen.findByText('Precisa de atenção')
    auth.value = { api: { get }, profile: { name: 'Gildo Cordeiro' }, activeRole: 'teacher' }
    view.rerender(
      <MemoryRouter>
        <HomePage />
      </MemoryRouter>,
    )
    await waitFor(() => expect(get).toHaveBeenCalledTimes(2))
  })
})
