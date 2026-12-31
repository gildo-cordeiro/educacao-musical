import { cleanup, render, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { MyPayoutsPage } from './MyPayoutsPage'
import type { MyPayouts } from './payoutsGateway'

const auth = vi.hoisted(() => ({ value: {} as unknown }))
vi.mock('../auth/AuthProvider', () => ({ useAuth: () => auth.value }))

afterEach(cleanup)

function show(response: MyPayouts) {
  const api = { get: vi.fn(async () => response) }
  auth.value = { api, profile: { name: 'Rodrigo', roles: ['teacher'] }, activeRole: 'teacher' }
  render(<MyPayoutsPage />)
  return api
}

const totals: MyPayouts = {
  received: 300,
  receivedCount: 3,
  toReceive: 100,
  toReceiveCount: 1,
  groups: [
    { status: 'paid', paidOn: '2027-03-05', payouts: 3, total: 300 },
    { status: 'pending', paidOn: null, payouts: 1, total: 100 },
  ],
  details: null,
}

describe('MyPayoutsPage', () => {
  it('shows totals per payment day and no student names by default', async () => {
    const api = show(totals)
    await screen.findByText('Pagamentos do mês')
    expect(screen.getByText('Pago em 05/03')).toBeTruthy()
    expect(screen.getByText('Aguardando pagamento')).toBeTruthy()
    expect(screen.getByText('Referente a 3 mensalidades')).toBeTruthy()
    expect(screen.getByText('Referente a 1 mensalidade')).toBeTruthy()
    expect(screen.queryByRole('region', { name: 'Por aluno' })).toBeNull()
    expect(api.get).toHaveBeenCalledWith(expect.stringMatching(/^\/payouts\/mine\?month=\d{4}-\d{2}$/))
  })

  it('shows the per-student list only when the API sends it', async () => {
    show({ ...totals, details: [{ id: 1, studentName: 'Helena Martins', instrumentName: 'Violão', status: 'paid', paidOn: '2027-03-05', amount: 100 }] })
    await screen.findByRole('region', { name: 'Por aluno' })
    expect(screen.getByText('Helena Martins')).toBeTruthy()
  })

  it('explains the empty month', async () => {
    show({ received: 0, receivedCount: 0, toReceive: 0, toReceiveCount: 0, groups: [], details: null })
    await screen.findByText('Nenhum repasse neste mês')
  })
})
