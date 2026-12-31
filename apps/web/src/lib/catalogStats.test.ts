import { describe, expect, it } from 'vitest'
import type { Enrollment } from '../pages/enrollmentsGateway'
import type { Slot } from '../pages/slotsGateway'
import type { Teacher } from '../pages/teachersGateway'
import { instructorsOf, instrumentNamesWithTier, instrumentStats, planEnrollments, plural, priceLadder, roomStats } from './catalogStats'
import type { InstrumentOption, PlanOption } from './enrollmentForm'

const drums: InstrumentOption = { id: 1, name: 'Bateria', priceTier: 'drums' }
const guitar: InstrumentOption = { id: 2, name: 'Guitarra', priceTier: 'standard' }
const planTwice: PlanOption = { id: 2, name: 'Plano 2x', classesPerWeek: 2, drumsPrice: 480, standardPrice: 420 }
const planOnce: PlanOption = { id: 1, name: 'Plano 1x', classesPerWeek: 1, drumsPrice: 280, standardPrice: 240 }
const plans: PlanOption[] = [planTwice, planOnce]

function enrollment(id: number, studentId: number, instrumentId: number, planId: number, status: 'active' | 'ended' = 'active'): Enrollment {
  return {
    id,
    studentId,
    studentName: 'Aluno',
    instrumentId,
    instrumentName: 'x',
    teacherId: 1,
    teacherName: 'Prof',
    planId,
    planName: 'Plano',
    classesPerWeek: 1,
    monthlyFee: 240,
    startDate: '2026-03-01',
    dueDay: 10,
    status,
    slots: [],
  }
}

function teacher(id: number, active: boolean, instrumentIds: number[]): Teacher {
  return {
    id,
    name: 'Prof',
    phone: null,
    pixKey: null,
    payoutPercentage: 50,
    active,
    hasLogin: true,
    instruments: instrumentIds.map((instrumentId) => ({ id: instrumentId, name: 'x' })),
  }
}

function slot(id: number, roomId: number, capacity: number, students: number, active = true): Slot {
  return {
    id,
    teacherId: 1,
    teacherName: 'Prof',
    roomId,
    roomName: 'Sala',
    weekday: 1,
    startTime: '14:00',
    durationMin: 45,
    kind: 'individual',
    capacity,
    active,
    students: Array.from({ length: students }, (_, index) => ({ enrollmentId: index, studentId: index, studentName: 'x' })),
  }
}

describe('instrumentStats', () => {
  it('counts each active student once and only active teachers of the instrument', () => {
    const enrollments = [enrollment(1, 10, 1, 1), enrollment(2, 10, 1, 2), enrollment(3, 11, 1, 1, 'ended'), enrollment(4, 12, 2, 1)]
    const teachers = [teacher(1, true, [1, 2]), teacher(2, false, [1]), teacher(3, true, [2])]
    expect(instrumentStats(drums, enrollments, teachers)).toEqual({ students: 1, teachers: 1 })
    expect(instrumentStats(guitar, enrollments, teachers)).toEqual({ students: 1, teachers: 2 })
  })
})

describe('roomStats', () => {
  it('adds up only the active slots of the room', () => {
    const slots = [slot(1, 5, 3, 2), slot(2, 5, 1, 1), slot(3, 5, 4, 0, false), slot(4, 6, 2, 2)]
    expect(roomStats(5, slots)).toEqual({ slots: 2, students: 3, seats: 4 })
  })

  it('is empty for a room without slots', () => {
    expect(roomStats(9, [])).toEqual({ slots: 0, students: 0, seats: 0 })
  })
})

describe('planEnrollments', () => {
  it('counts active enrollments of the plan', () => {
    const enrollments = [enrollment(1, 10, 1, 1), enrollment(2, 11, 2, 1), enrollment(3, 12, 2, 1, 'ended'), enrollment(4, 13, 2, 2)]
    expect(planEnrollments(planOnce, enrollments)).toBe(2)
  })
})

describe('priceLadder', () => {
  it('lists the price of each plan by classes per week, using the instrument tier', () => {
    expect(priceLadder(drums, plans)).toEqual([
      { classesPerWeek: 1, price: 280 },
      { classesPerWeek: 2, price: 480 },
    ])
    expect(priceLadder(guitar, plans)).toEqual([
      { classesPerWeek: 1, price: 240 },
      { classesPerWeek: 2, price: 420 },
    ])
  })
})

describe('plural', () => {
  it('uses the singular only for one', () => {
    expect(plural(1, 'aluno', 'alunos')).toBe('1 aluno')
    expect(plural(0, 'aluno', 'alunos')).toBe('0 alunos')
  })
})

describe('instructorsOf', () => {
  it('lists only active teachers of the instrument', () => {
    const teachers = [teacher(1, true, [1]), teacher(2, false, [1]), teacher(3, true, [2])]
    expect(instructorsOf(drums, teachers).map((item) => item.id)).toEqual([1])
  })
})

describe('instrumentNamesWithTier', () => {
  it('lists the names that share a price tier', () => {
    expect(instrumentNamesWithTier([drums, guitar, { id: 3, name: 'Violão', priceTier: 'standard' }], 'standard')).toEqual(['Guitarra', 'Violão'])
  })
})
