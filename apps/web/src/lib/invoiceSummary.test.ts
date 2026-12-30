import { describe, expect, it } from 'vitest'
import type { Invoice } from '../pages/invoicesGateway'
import { countByFilter, filterInvoices, summarize } from './invoiceSummary'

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
})
