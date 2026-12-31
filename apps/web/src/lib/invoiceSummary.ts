import type { Invoice } from '../pages/invoicesGateway'

export type InvoiceFilter = 'all' | Invoice['status']

export interface InvoiceSummary {
  expected: number
  received: number
  pending: number
  schoolKeeps: number
}

function cents(value: number): number {
  return Math.round(value * 100)
}

export function summarize(invoices: Invoice[]): InvoiceSummary {
  let expected = 0
  let received = 0
  let schoolKeeps = 0
  for (const invoice of invoices) {
    expected += cents(invoice.amount)
    if (invoice.status === 'paid') {
      received += cents(invoice.amount)
      schoolKeeps += cents(invoice.schoolNet ?? 0)
    }
  }
  return {
    expected: expected / 100,
    received: received / 100,
    pending: (expected - received) / 100,
    schoolKeeps: schoolKeeps / 100,
  }
}

export function countByFilter(invoices: Invoice[]): Record<InvoiceFilter, number> {
  const counts: Record<InvoiceFilter, number> = { all: invoices.length, paid: 0, overdue: 0, due_soon: 0, open: 0 }
  for (const invoice of invoices) counts[invoice.status] += 1
  return counts
}

function plain(text: string): string {
  return text.normalize('NFD').replace(/\p{Diacritic}/gu, '').toLowerCase()
}

export interface InvoiceCriteria {
  search: string
  instrument: string
  method: string
}

export const NO_CRITERIA: InvoiceCriteria = { search: '', instrument: '', method: '' }

export function matchesCriteria(invoice: Invoice, criteria: InvoiceCriteria): boolean {
  const term = plain(criteria.search.trim())
  return (
    (term === '' || plain(invoice.studentName).includes(term)) &&
    (criteria.instrument === '' || invoice.instrumentName === criteria.instrument) &&
    (criteria.method === '' || invoice.paymentMethod === criteria.method)
  )
}

export function filterInvoices(
  invoices: Invoice[],
  filter: InvoiceFilter,
  search: string,
  criteria: Pick<InvoiceCriteria, 'instrument' | 'method'> = NO_CRITERIA,
): Invoice[] {
  return invoices.filter(
    (invoice) => (filter === 'all' || invoice.status === filter) && matchesCriteria(invoice, { ...criteria, search }),
  )
}

export type InvoiceSortKey = 'situation' | 'student' | 'due' | 'amount'
export type SortDirection = 'asc' | 'desc'

export interface InvoiceSort {
  key: InvoiceSortKey
  direction: SortDirection
}

export const DEFAULT_SORT: InvoiceSort = { key: 'situation', direction: 'asc' }

const STATUS_ORDER: Record<Invoice['status'], number> = { overdue: 0, due_soon: 1, open: 2, paid: 3 }

function compareBy(key: InvoiceSortKey, a: Invoice, b: Invoice): number {
  switch (key) {
    case 'student':
      return a.studentName.localeCompare(b.studentName, 'pt-BR', { sensitivity: 'base' })
    case 'due':
      return a.dueDate.localeCompare(b.dueDate)
    case 'amount':
      return a.amount - b.amount
    case 'situation':
      return STATUS_ORDER[a.status] - STATUS_ORDER[b.status]
  }
}

export function sortInvoices(invoices: Invoice[], sort: InvoiceSort): Invoice[] {
  const sign = sort.direction === 'asc' ? 1 : -1
  return [...invoices].sort(
    (a, b) =>
      sign * compareBy(sort.key, a, b) ||
      compareBy('due', a, b) ||
      compareBy('student', a, b) ||
      a.id - b.id,
  )
}

export function instrumentsOf(invoices: Invoice[]): string[] {
  return [...new Set(invoices.map((invoice) => invoice.instrumentName))].sort((a, b) => a.localeCompare(b, 'pt-BR'))
}
