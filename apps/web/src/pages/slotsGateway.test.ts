import { describe, expect, it } from 'vitest'
import { filterSlots, kindText, situationOf, slotTitle, studentsText, type Slot } from './slotsGateway'

function slot(overrides: Partial<Slot>): Slot {
  return {
    id: 1,
    teacherId: 1,
    teacherName: 'Rodrigo',
    roomId: 1,
    roomName: 'Sala 1',
    weekday: 1,
    startTime: '16:00:00',
    durationMin: 60,
    kind: 'individual',
    capacity: 1,
    active: true,
    students: [],
    ...overrides,
  }
}

const student = (id: number, name: string) => ({ enrollmentId: id, studentId: id, studentName: name })

describe('slots', () => {
  it('is free until the spots are taken, full after, and inactive when turned off', () => {
    expect(situationOf(slot({}))).toBe('free')
    expect(situationOf(slot({ students: [student(1, 'Ana')] }))).toBe('full')
    expect(situationOf(slot({ kind: 'group', capacity: 4, students: [student(1, 'A')] }))).toBe('free')
    expect(situationOf(slot({ active: false }))).toBe('inactive')
  })

  it('describes the kind, the students and the title', () => {
    const group = slot({ kind: 'group', capacity: 4, students: [student(1, 'Bruno'), student(2, 'Davi')] })
    expect(kindText(slot({}))).toBe('Individual')
    expect(kindText(group)).toBe('Grupo · 2 de 4 vagas')
    expect(studentsText(group)).toBe('Bruno, Davi')
    expect(studentsText(slot({}))).toBe('Livre')
    expect(studentsText(slot({ kind: 'group', capacity: 5, students: [1, 2, 3, 4].map((id) => student(id, `A${id}`)) }))).toBe('4 alunos')
    expect(slotTitle(slot({}))).toBe('Seg 16:00')
  })

  it('hides inactive slots unless asked and filters by teacher', () => {
    const all = [slot({ id: 1 }), slot({ id: 2, active: false }), slot({ id: 3, teacherId: 2 })]
    expect(filterSlots(all, null, false).map((item) => item.id)).toEqual([1, 3])
    expect(filterSlots(all, null, true).map((item) => item.id)).toEqual([1, 2, 3])
    expect(filterSlots(all, 2, true).map((item) => item.id)).toEqual([3])
  })
})
