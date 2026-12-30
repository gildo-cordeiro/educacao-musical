import { describe, expect, it } from 'vitest'
import { groupByTeacher, type Payout } from './payoutsGateway'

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
