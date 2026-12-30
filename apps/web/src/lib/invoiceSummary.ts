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

export function filterInvoices(invoices: Invoice[], filter: InvoiceFilter, search: string): Invoice[] {
  const term = plain(search.trim())
  return invoices.filter(
    (invoice) =>
      (filter === 'all' || invoice.status === filter) && (term === '' || plain(invoice.studentName).includes(term)),
  )
}
