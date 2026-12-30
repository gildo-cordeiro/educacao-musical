import type { ApiClient } from '../api/apiClient'
import { apiMonth } from '../lib/months'

export interface Invoice {
  id: number
  referenceMonth: string
  dueDate: string
  amount: number
  status: 'paid' | 'overdue' | 'due_soon' | 'open'
  paidOn: string | null
  paymentMethod: 'pix' | 'cash' | 'card' | null
  schoolNet: number | null
  studentName: string
  studentPhone: string | null
  guardianName: string | null
  guardianPhone: string | null
  instrumentName: string
}

export type PaymentMethod = 'pix' | 'cash' | 'card'

export class InvoicesGateway {
  constructor(private readonly api: ApiClient) {}

  async list(month: string): Promise<Invoice[]> {
    const response = await this.api.get<{ invoices: Invoice[] }>(`/invoices?month=${apiMonth(month)}`)
    return response.invoices
  }

  async ofStudent(studentId: number): Promise<Invoice[]> {
    const response = await this.api.get<{ invoices: Invoice[] }>(`/students/${studentId}/invoices`)
    return response.invoices
  }

  generate(month: string): Promise<{ created: number }> {
    return this.api.post(`/invoices/generate?month=${apiMonth(month)}`)
  }

  recordPayment(id: number, paidOn: string, method: PaymentMethod, cardFee: number | null): Promise<void> {
    return this.api.post(`/invoices/${id}/payment`, { paidOn, method, ...(cardFee === null ? {} : { cardFee }) })
  }

  undoPayment(id: number): Promise<{ payoutKept: boolean }> {
    return this.api.delete(`/invoices/${id}/payment`)
  }
}
