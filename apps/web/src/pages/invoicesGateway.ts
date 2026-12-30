import type { ApiClient } from '../api/apiClient'

function apiMonth(month: string): string {
  return month.slice(0, 7)
}

export interface Invoice {
  id: number
  referenceMonth: string
  dueDate: string
  amount: number
  status: 'paid' | 'overdue' | 'due_soon' | 'open'
  paidOn: string | null
  paymentMethod: 'pix' | 'cash' | 'card' | null
  studentName: string
  guardianName: string | null
  instrumentName: string
}

export type PaymentMethod = 'pix' | 'cash' | 'card'

export class InvoicesGateway {
  constructor(private readonly api: ApiClient) {}

  async list(month: string): Promise<Invoice[]> {
    const response = await this.api.get<{ invoices: Invoice[] }>(`/invoices?month=${apiMonth(month)}`)
    return response.invoices
  }

  generate(month: string): Promise<{ created: number }> {
    return this.api.post(`/invoices/generate?month=${apiMonth(month)}`)
  }

  recordPayment(id: number, paidOn: string, method: PaymentMethod): Promise<void> {
    return this.api.post(`/invoices/${id}/payment`, { paidOn, method })
  }

  undoPayment(id: number): Promise<{ payoutKept: boolean }> {
    return this.api.delete(`/invoices/${id}/payment`)
  }
}
