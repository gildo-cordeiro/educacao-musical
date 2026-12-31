import { cleanup, render, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { InvoicesPage } from './InvoicesPage'

const auth = vi.hoisted(() => ({ value: {} as unknown }))
vi.mock('../auth/AuthProvider', () => ({ useAuth: () => auth.value }))

afterEach(cleanup)

const open = {
    id: 3,
    referenceMonth: '2027-03-01',
    dueDate: '2099-03-10',
    amount: 200,
    status: 'open',
    paidOn: null,
    paymentMethod: null,
    cardFee: 0,
    schoolNet: null,
    studentName: 'Helena Martins',
    studentPhone: null,
    guardianName: 'Marina Martins',
    guardianPhone: '85988887777',
    instrumentName: 'Violão',
}
const paid = {
  ...open,
  id: 4,
  status: 'paid',
  paidOn: '2027-03-05',
  paymentMethod: 'card',
  cardFee: 6,
  schoolNet: 91,
  studentName: 'Pedro Lima',
}

function show(activeRole: string, withFigures = true) {
  const rows = withFigures ? [open, paid] : [open, { ...paid, cardFee: 0, schoolNet: null }]
  const api = { get: vi.fn(async () => ({ invoices: rows })) }
  auth.value = { api, profile: { name: 'Rodrigo' }, profileError: null, activeRole }
  render(<InvoicesPage />)
}

describe('InvoicesPage', () => {
  it('lets the administrator record payments and see what stays with the school', async () => {
    show('owner')
    await screen.findByText('Helena Martins')
    expect(screen.getByRole('button', { name: 'Dar baixa' })).toBeTruthy()
    expect(screen.getByRole('button', { name: 'Desfazer pagamento' })).toBeTruthy()
    expect(screen.getByText('Fica para a escola')).toBeTruthy()
  })

  it('shows a teacher the invoices of their students with no action and no school figure', async () => {
    show('teacher', false)
    await screen.findByText('Helena Martins')
    expect(screen.getByText('Pedro Lima')).toBeTruthy()
    expect(screen.getByRole('heading', { name: 'Mensalidades dos meus alunos' })).toBeTruthy()
    expect(screen.queryByRole('button', { name: 'Dar baixa' })).toBeNull()
    expect(screen.queryByRole('button', { name: 'Desfazer pagamento' })).toBeNull()
    expect(screen.queryByRole('link', { name: /Lembrar/ })).toBeNull()
    expect(screen.queryByText('Fica para a escola')).toBeNull()
    expect(screen.getByText('Previsto')).toBeTruthy()
  })
})
