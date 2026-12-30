import { describe, expect, it, vi } from 'vitest'
import type { ApiClient } from '../api/apiClient'
import { EnrollmentsGateway, filterEnrollments, scheduleOf, teachersOf, type Enrollment } from './enrollmentsGateway'

function enrollment(id: number, teacherId: number, teacherName: string, status: Enrollment['status'], slots: Enrollment['slots'] = []): Enrollment {
  return {
    id,
    studentId: id,
    studentName: `Aluno ${id}`,
    instrumentId: 1,
    instrumentName: 'Violão',
    teacherId,
    teacherName,
    planId: 1,
    planName: '1x por semana',
    classesPerWeek: 1,
    monthlyFee: null,
    startDate: '2026-02-03',
    dueDay: 10,
    status,
    slots,
  }
}

const all = [
  enrollment(1, 1, 'Zélia', 'active', [{ id: 1, weekday: 2, startTime: '17:00:00', durationMin: 60, roomName: 'A' }]),
  enrollment(2, 2, 'Ábaco', 'ended'),
  enrollment(3, 2, 'Ábaco', 'active'),
]

describe('enrollments', () => {
  it('describes the weekly slots, or says there is none', () => {
    expect(scheduleOf(all[0]!)).toBe('Ter 17:00')
    expect(scheduleOf(all[1]!)).toBe('Sem horário')
  })

  it('hides ended enrollments unless asked and filters by teacher', () => {
    expect(filterEnrollments(all, null, false).map((item) => item.id)).toEqual([1, 3])
    expect(filterEnrollments(all, null, true).map((item) => item.id)).toEqual([1, 2, 3])
    expect(filterEnrollments(all, 2, true).map((item) => item.id)).toEqual([2, 3])
  })

  it('lists each teacher once, sorted by name', () => {
    expect(teachersOf(all).map((teacher) => teacher.name)).toEqual(['Ábaco', 'Zélia'])
  })

  it('asks the API for one student when given an id', async () => {
    const get = vi.fn(async () => ({ enrollments: [] }))
    await new EnrollmentsGateway({ get } as unknown as ApiClient).list(7)
    expect(get).toHaveBeenCalledWith('/enrollments?studentId=7')
  })
})

describe('EnrollmentsGateway without the list in the response', () => {
  it('reads an empty list instead of failing', async () => {
    const api = { get: vi.fn().mockResolvedValue({}) } as unknown as ApiClient
    expect(await new EnrollmentsGateway(api).list(1)).toEqual([])
  })
})
