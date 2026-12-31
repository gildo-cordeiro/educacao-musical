import { describe, expect, it } from 'vitest'
import type { Invoice } from '../pages/invoicesGateway'
import { DEFAULT_SORT, countByFilter, filterInvoices, instrumentsOf, matchesCriteria, sortInvoices, summarize } from './invoiceSummary'

function invoice(id: number, status: Invoice['status'], amount: number, name = 'Aluno', schoolNet: number | null = null): Invoice {
  return {
    id,
    referenceMonth: '2026-12-01',
    dueDate: '2026-12-10',
    amount,
    status,
    paidOn: null,
    paymentMethod: null,
    schoolNet,
    studentName: name,
    studentPhone: null,
    guardianName: null,
    guardianPhone: null,
    instrumentName: 'Violão',
  }
}

const all = [
  invoice(1, 'paid', 280.1, 'Ana Beatriz', 100.05),
  invoice(2, 'overdue', 340.2, 'Lucas'),
  invoice(3, 'open', 300, 'Camila'),
]

describe('invoiceSummary', () => {
  it('sums expected, received, pending and what stays with the school without float drift', () => {
    expect(summarize(all)).toEqual({ expected: 920.3, received: 280.1, pending: 640.2, schoolKeeps: 100.05 })
  })

  it('counts invoices per status', () => {
    expect(countByFilter(all)).toEqual({ all: 3, paid: 1, overdue: 1, due_soon: 0, open: 1 })
  })

  it('filters by status and by name ignoring accents and case', () => {
    expect(filterInvoices(all, 'overdue', '').map((i) => i.id)).toEqual([2])
    expect(filterInvoices(all, 'all', 'CÁMILA').map((i) => i.id)).toEqual([3])
    expect(filterInvoices(all, 'paid', 'lucas')).toEqual([])
  })

  it('filters by instrument and payment method together with status and name', () => {
    const overdueKeyboard = { ...invoice(3, 'overdue', 60, 'Caio'), instrumentName: 'Teclado' }
    const mixed = [
      { ...invoice(1, 'paid', 60, 'Ana'), instrumentName: 'Teclado', paymentMethod: 'pix' as const },
      { ...invoice(2, 'paid', 60, 'Bia'), instrumentName: 'Violão', paymentMethod: 'cash' as const },
      overdueKeyboard,
    ]
    expect(filterInvoices(mixed, 'all', '', { instrument: 'Teclado', method: '' }).map((i) => i.id)).toEqual([1, 3])
    expect(filterInvoices(mixed, 'all', '', { instrument: '', method: 'cash' }).map((i) => i.id)).toEqual([2])
    expect(filterInvoices(mixed, 'paid', 'ana', { instrument: 'Teclado', method: 'pix' }).map((i) => i.id)).toEqual([1])
    expect(matchesCriteria(overdueKeyboard, { search: '', instrument: 'Violão', method: '' })).toBe(false)
  })

  it('lists the instruments of the month once, in alphabetical order', () => {
    const mixed = [
      { ...invoice(1, 'paid', 60), instrumentName: 'Violão' },
      { ...invoice(2, 'paid', 60), instrumentName: 'Bateria' },
      { ...invoice(3, 'paid', 60), instrumentName: 'Violão' },
    ]
    expect(instrumentsOf(mixed)).toEqual(['Bateria', 'Violão'])
  })

  describe('sortInvoices', () => {
    const rows = [
      { ...invoice(1, 'paid', 120, 'Ícaro'), dueDate: '2026-12-02' },
      { ...invoice(2, 'overdue', 60, 'Bruna'), dueDate: '2026-12-15' },
      { ...invoice(3, 'overdue', 80, 'Ana'), dueDate: '2026-12-05' },
      { ...invoice(4, 'open', 60, 'Caio'), dueDate: '2026-12-20' },
    ]
    const ids = (sorted: Invoice[]) => sorted.map((i) => i.id)

    it('puts pending first by default, the oldest due date first within a status', () => {
      expect(ids(sortInvoices(rows, DEFAULT_SORT))).toEqual([3, 2, 4, 1])
    })

    it('sorts by student name in Portuguese order, in both directions', () => {
      expect(ids(sortInvoices(rows, { key: 'student', direction: 'asc' }))).toEqual([3, 2, 4, 1])
      expect(ids(sortInvoices(rows, { key: 'student', direction: 'desc' }))).toEqual([1, 4, 2, 3])
    })

    it('sorts by due date', () => {
      expect(ids(sortInvoices(rows, { key: 'due', direction: 'asc' }))).toEqual([1, 3, 2, 4])
      expect(ids(sortInvoices(rows, { key: 'due', direction: 'desc' }))).toEqual([4, 2, 3, 1])
    })

    it('sorts by amount and breaks ties by due date', () => {
      expect(ids(sortInvoices(rows, { key: 'amount', direction: 'desc' }))).toEqual([1, 3, 2, 4])
      expect(ids(sortInvoices(rows, { key: 'amount', direction: 'asc' }))).toEqual([2, 4, 3, 1])
    })

    it('does not change the list it receives', () => {
      const before = ids(rows)
      sortInvoices(rows, { key: 'amount', direction: 'desc' })
      expect(ids(rows)).toEqual(before)
    })
  })
})
