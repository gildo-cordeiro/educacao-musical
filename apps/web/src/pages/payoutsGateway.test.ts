import { describe, expect, it, vi } from 'vitest'
import type { ApiClient } from '../api/apiClient'
import { groupByTeacher, PayoutsGateway, totalsOf, type Payout } from './payoutsGateway'

function payout(id: number, teacherId: number, teacherName: string): Payout {
  return {
    id,
    amount: 100,
    status: 'pending',
    paidOn: null,
    teacherId,
    teacherName,
    teacherPixKey: null,
    referenceMonth: '2027-03-01',
    studentName: `Aluno ${id}`,
    instrumentName: 'Violão',
  }
}

describe('groupByTeacher', () => {
  it('groups payouts by teacher and sorts the teachers by name', () => {
    const groups = groupByTeacher([payout(1, 2, 'Zélia'), payout(2, 1, 'Ábaco'), payout(3, 2, 'Zélia')])
    expect(groups.map((group) => group.teacherName)).toEqual(['Ábaco', 'Zélia'])
    expect(groups[1]?.payouts.map((item) => item.id)).toEqual([1, 3])
  })
})

describe('totalsOf', () => {
  it('splits what was paid from what is still to pay without float drift', () => {
    const items = [
      { ...payout(1, 1, 'A'), amount: 110.1, status: 'paid' as const },
      { ...payout(2, 1, 'A'), amount: 100.2 },
    ]
    expect(totalsOf(items)).toEqual({ total: 210.3, paid: 110.1, pending: 100.2 })
  })
})

describe('PayoutsGateway', () => {
  it('asks the API for the month as yyyy-MM, the format it accepts', async () => {
    const get = vi.fn(async () => ({ payouts: [] }))
    await new PayoutsGateway({ get } as unknown as ApiClient).list('2026-12-01')
    expect(get).toHaveBeenCalledWith('/payouts?month=2026-12')
  })
})
