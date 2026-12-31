import type { ApiClient } from '../api/apiClient'
import { apiMonth } from '../lib/months'

export interface Payout {
  id: number
  amount: number
  status: 'pending' | 'paid'
  paidOn: string | null
  teacherId: number
  teacherName: string
  teacherPixKey: string | null
  referenceMonth: string
  studentName: string
  instrumentName: string
}

export interface MyPayoutGroup {
  status: 'pending' | 'paid'
  paidOn: string | null
  payouts: number
  total: number
}

export interface MyPayoutDetail {
  id: number
  amount: number
  status: 'pending' | 'paid'
  paidOn: string | null
  studentName: string
  instrumentName: string
}

export interface MyPayouts {
  received: number
  receivedCount: number
  toReceive: number
  toReceiveCount: number
  groups: MyPayoutGroup[]
  details: MyPayoutDetail[] | null
}

export class PayoutsGateway {
  constructor(private readonly api: ApiClient) {}

  async list(month: string): Promise<Payout[]> {
    const response = await this.api.get<{ payouts: Payout[] }>(`/payouts?month=${apiMonth(month)}`)
    return response.payouts
  }

  mine(month: string): Promise<MyPayouts> {
    return this.api.get(`/payouts/mine?month=${apiMonth(month)}`)
  }

  markPaid(ids: number[], paidOn: string): Promise<{ marked: number }> {
    return this.api.post('/payouts/paid', { ids, paidOn })
  }

  undoPayment(id: number): Promise<void> {
    return this.api.delete(`/payouts/${id}/payment`)
  }
}

export interface TeacherPayouts {
  teacherId: number
  teacherName: string
  teacherPixKey: string | null
  payouts: Payout[]
}

export function groupByTeacher(payouts: Payout[]): TeacherPayouts[] {
  const groups = new Map<number, TeacherPayouts>()
  for (const payout of payouts) {
    const group = groups.get(payout.teacherId) ?? {
      teacherId: payout.teacherId,
      teacherName: payout.teacherName,
      teacherPixKey: payout.teacherPixKey,
      payouts: [],
    }
    group.payouts.push(payout)
    groups.set(payout.teacherId, group)
  }
  return [...groups.values()].sort((a, b) => a.teacherName.localeCompare(b.teacherName, 'pt-BR'))
}

export interface PayoutTotals {
  total: number
  paid: number
  pending: number
}

export function totalsOf(payouts: Payout[]): PayoutTotals {
  let paid = 0
  let pending = 0
  for (const payout of payouts) {
    const value = Math.round(payout.amount * 100)
    if (payout.status === 'paid') paid += value
    else pending += value
  }
  return { total: (paid + pending) / 100, paid: paid / 100, pending: pending / 100 }
}
