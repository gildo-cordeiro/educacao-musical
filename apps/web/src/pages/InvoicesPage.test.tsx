import { cleanup, fireEvent, render, screen, within } from '@testing-library/react'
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

  describe('sorting and filtering', () => {
    const rows = [
      { ...open, id: 10, studentName: 'Caio', instrumentName: 'Violão', dueDate: '2099-03-20' },
      { ...paid, id: 11, studentName: 'Ana', instrumentName: 'Teclado', dueDate: '2099-03-02' },
      { ...open, id: 12, status: 'overdue', studentName: 'Bruna', instrumentName: 'Teclado', dueDate: '2099-03-05' },
    ]

    async function showRows() {
      auth.value = { api: { get: vi.fn(async () => ({ invoices: rows })) }, profile: { name: 'Gildo' }, profileError: null, activeRole: 'owner' }
      render(<InvoicesPage />)
      await screen.findByText('Caio')
    }

    function names() {
      return within(screen.getByRole('list'))
        .getAllByRole('listitem')
        .map((item) => item.querySelector('.font-semibold')?.textContent)
    }

    it('lists pending first and lets the header change the order', async () => {
      await showRows()
      expect(names()).toEqual(['Bruna', 'Caio', 'Ana'])
      fireEvent.click(screen.getByRole('button', { name: 'Ordenar por aluno' }))
      expect(names()).toEqual(['Ana', 'Bruna', 'Caio'])
      fireEvent.click(screen.getByRole('button', { name: 'Ordenar por aluno' }))
      expect(names()).toEqual(['Caio', 'Bruna', 'Ana'])
      fireEvent.click(screen.getByRole('button', { name: 'Ordenar por valor' }))
      expect(names()[0]).toBe('Ana')
    })

    it('filters by instrument, shows the total of what is listed and clears the filters', async () => {
      await showRows()
      fireEvent.change(screen.getByLabelText('Instrumento'), { target: { value: 'Teclado' } })
      expect(names()).toEqual(['Bruna', 'Ana'])
      expect(screen.getByText(/Mostrando 2 de 3/)).toBeTruthy()
      expect(screen.getByRole('button', { name: /Atrasada \(1\)/ })).toBeTruthy()
      fireEvent.click(screen.getByRole('button', { name: 'Limpar filtros' }))
      expect(names()).toHaveLength(3)
      expect(screen.queryByRole('button', { name: 'Limpar filtros' })).toBeNull()
    })

    it('filters by payment method', async () => {
      await showRows()
      fireEvent.change(screen.getByLabelText('Forma de pagamento'), { target: { value: 'card' } })
      expect(names()).toEqual(['Ana'])
    })

    it('says "1 mensalidade" in the singular', async () => {
      auth.value = { api: { get: vi.fn(async () => ({ invoices: [rows[0]] })) }, profile: { name: 'Gildo' }, profileError: null, activeRole: 'owner' }
      render(<InvoicesPage />)
      await screen.findByText('Caio')
      expect(screen.getByText(/^1 mensalidade ·/)).toBeTruthy()
    })

    it('clears the filters when the month changes', async () => {
      await showRows()
      fireEvent.change(screen.getByLabelText('Instrumento'), { target: { value: 'Teclado' } })
      fireEvent.click(screen.getByRole('button', { name: 'Próximo mês' }))
      await screen.findByText('Caio')
      expect((screen.getByLabelText('Instrumento') as HTMLSelectElement).value).toBe('')
    })
  })
})
