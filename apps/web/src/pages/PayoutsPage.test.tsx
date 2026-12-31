import { cleanup, render, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { PayoutsPage } from './PayoutsPage'

const auth = vi.hoisted(() => ({ value: {} as unknown }))
vi.mock('../auth/AuthProvider', () => ({ useAuth: () => auth.value }))

afterEach(cleanup)

const payout = {
  id: 7,
  amount: 100,
  status: 'pending',
  paidOn: null,
  teacherId: 2,
  teacherName: 'Marina Souza',
  teacherPixKey: 'marina@pix.com',
  referenceMonth: '2027-03-01',
  studentName: 'Helena Martins',
  instrumentName: 'Violão',
}
const paidPayout = { ...payout, id: 8, status: 'paid', paidOn: '2027-03-05', studentName: 'Pedro Lima' }
const payouts = [payout, paidPayout]

function show(activeRole: string, rows = payouts) {
  const api = { get: vi.fn(async () => ({ payouts: rows })) }
  auth.value = { api, profile: { name: 'Rodrigo' }, activeRole }
  render(<PayoutsPage />)
}

describe('PayoutsPage', () => {
  it('lets the administrator pay and copy the Pix key', async () => {
    show('owner')
    await screen.findByText('Helena Martins')
    expect(screen.getByRole('button', { name: 'Marcar como pago' })).toBeTruthy()
    expect(screen.getByRole('button', { name: 'Desfazer pagamento' })).toBeTruthy()
    expect(screen.getByRole('button', { name: /Pagar tudo/ })).toBeTruthy()
    expect(screen.getByText(/marina@pix.com/)).toBeTruthy()
  })

  it('shows a teacher the same list with no payment action and no Pix key', async () => {
    show('teacher')
    await screen.findByText('Helena Martins')
    expect(screen.queryByRole('button', { name: 'Marcar como pago' })).toBeNull()
    expect(screen.queryByRole('button', { name: /Pagar tudo/ })).toBeNull()
    expect(screen.queryByRole('button', { name: 'Desfazer pagamento' })).toBeNull()
    expect(screen.queryByText(/Pix/)).toBeNull()
  })

  it('shows the totals row of a teacher without the per-student view', async () => {
    show('teacher', [{ ...payout, id: -1, studentName: '2 repasses', instrumentName: '' }])
    const row = (await screen.findByText('2 repasses')).parentElement
    expect(row?.textContent).toBe('2 repasses')
    expect(screen.queryByRole('button', { name: 'Marcar como pago' })).toBeNull()
  })
})
