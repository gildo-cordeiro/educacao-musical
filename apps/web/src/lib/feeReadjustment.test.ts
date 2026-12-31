import { describe, expect, it } from 'vitest'
import type { FeeDifference } from '../pages/enrollmentsGateway'
import { groupFeeDifferences, monthlyIncrease, readjustmentMonths } from './feeReadjustment'

function difference(id: number, plan: string, instrument: string, current: number, planFee: number): FeeDifference {
  return { enrollmentId: id, studentName: `Aluno ${id}`, instrumentName: instrument, planName: plan, classesPerWeek: 1, currentFee: current, planFee }
}

describe('groupFeeDifferences', () => {
  it('groups by plan and current value, listing each instrument once', () => {
    const groups = groupFeeDifferences([
      difference(1, 'Start', 'Violão', 60, 70),
      difference(2, 'Start', 'Teclado', 60, 70),
      difference(3, 'Start', 'Violão', 60, 70),
      difference(4, 'Comfort', 'Teclado', 120, 140),
    ])
    expect(groups.map((group) => [group.planName, group.currentFee, group.members.length, group.instrumentNames])).toEqual([
      ['Start', 60, 3, ['Violão', 'Teclado']],
      ['Comfort', 120, 1, ['Teclado']],
    ])
  })

  it('preselects only the largest group of each plan', () => {
    const groups = groupFeeDifferences([
      difference(1, 'Start', 'Violão', 60, 70),
      difference(2, 'Start', 'Violão', 60, 70),
      difference(3, 'Start', 'Violão', 50, 70),
      difference(4, 'Comfort', 'Teclado', 120, 140),
    ])
    expect(groups.map((group) => group.preselected)).toEqual([true, false, true])
  })

  it('sums how much the monthly total rises', () => {
    const [group] = groupFeeDifferences([difference(1, 'Start', 'Violão', 60, 70), difference(2, 'Start', 'Violão', 60, 70)])
    expect(monthlyIncrease(group!)).toBe(20)
  })
})

describe('readjustmentMonths', () => {
  it('offers the current and the next month', () => {
    expect(readjustmentMonths('2026-12-01')).toEqual([
      { value: '2026-12', label: 'Dezembro de 2026' },
      { value: '2027-01', label: 'Janeiro de 2027' },
    ])
  })
})

describe('groupFeeDifferences with both price tiers', () => {
  it('preselects the largest group of each plan price', () => {
    const groups = groupFeeDifferences([
      difference(1, 'Start', 'Violão', 60, 70),
      difference(2, 'Start', 'Bateria', 80, 90),
    ])
    expect(groups.map((group) => group.preselected)).toEqual([true, true])
  })
})
