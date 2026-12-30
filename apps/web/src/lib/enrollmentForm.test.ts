import { describe, expect, it } from 'vitest'
import type { Slot } from '../pages/slotsGateway'
import { dayOfMonth, eligibleSlots, formatMoneyInput, parseMoneyInput, suggestedFee } from './enrollmentForm'

const plan = { id: 1, name: '2x', classesPerWeek: 2, drumsPrice: 400, standardPrice: 280 }

function slot(id: number, teacherId: number, over: Partial<Slot> = {}): Slot {
  return {
    id,
    teacherId,
    teacherName: 'P',
    roomId: 1,
    roomName: 'S',
    weekday: 1,
    startTime: '10:00:00',
    durationMin: 60,
    kind: 'individual',
    capacity: 1,
    active: true,
    students: [],
    ...over,
  }
}

describe('enrollmentForm', () => {
  it('suggests the plan price for the instrument tier', () => {
    expect(suggestedFee(plan, { id: 1, name: 'Violão', priceTier: 'standard' })).toBe(280)
    expect(suggestedFee(plan, { id: 2, name: 'Bateria', priceTier: 'drums' })).toBe(400)
    expect(suggestedFee(undefined, undefined)).toBeNull()
  })

  it('offers the free and active slots of the teacher, plus the ones this enrollment already holds', () => {
    const taken = slot(2, 1, { students: [{ enrollmentId: 9, studentId: 9, studentName: 'X' }] })
    const all = [slot(1, 1), taken, slot(3, 1, { active: false }), slot(4, 2)]
    expect(eligibleSlots(all, 1, null).map((item) => item.id)).toEqual([1])
    expect(eligibleSlots(all, 1, 9).map((item) => item.id)).toEqual([1, 2])
    expect(eligibleSlots(all, null, null)).toEqual([])
  })

  it('reads and writes money the Brazilian way', () => {
    expect(parseMoneyInput('1.500,50')).toBe(1500.5)
    expect(parseMoneyInput('280,00')).toBe(280)
    expect(parseMoneyInput('70.5')).toBe(70.5)
    expect(parseMoneyInput('')).toBeNull()
    expect(formatMoneyInput(280)).toBe('280,00')
  })

  it('takes the due day from the start date', () => {
    expect(dayOfMonth('2026-02-03')).toBe(3)
  })
})
