import { describe, expect, it } from 'vitest'
import { durationOptions, emptySlotForm, slotFormError, slotFormFrom, slotRequest } from './slotForm'
import type { Slot } from '../pages/slotsGateway'

const slot: Slot = {
  id: 1,
  teacherId: 3,
  teacherName: 'Rodrigo',
  roomId: 2,
  roomName: 'Sala 2',
  weekday: 3,
  startTime: '16:00:00',
  durationMin: 50,
  kind: 'group',
  capacity: 6,
  active: true,
  students: [],
}

describe('slot form', () => {
  it('starts from the clicked day and time', () => {
    expect(emptySlotForm({ weekday: 4, startTime: '19:00' })).toMatchObject({ weekday: '4', startTime: '19:00', kind: 'individual', capacity: '1', active: true })
  })

  it('fills from an existing slot with the time cut to hours and minutes', () => {
    expect(slotFormFrom(slot)).toMatchObject({ teacherId: '3', roomId: '2', weekday: '3', startTime: '16:00', durationMin: '50', kind: 'group', capacity: '6' })
  })

  it('asks for teacher, room and start time first', () => {
    const form = emptySlotForm()
    expect(slotFormError(form, 0)).toBe('Escolha o professor.')
    expect(slotFormError({ ...form, teacherId: '1' }, 0)).toBe('Escolha a sala.')
    expect(slotFormError({ ...form, teacherId: '1', roomId: '1', startTime: '' }, 0)).toBe('Informe o horário de início.')
    expect(slotFormError({ ...form, teacherId: '1', roomId: '1' }, 0)).toBeNull()
  })

  it('limits group spots and never goes under the enrolled students', () => {
    const form = { ...slotFormFrom(slot) }
    expect(slotFormError({ ...form, capacity: '1' }, 0)).toBe('Turma de grupo tem de 2 a 50 vagas.')
    expect(slotFormError({ ...form, capacity: '51' }, 0)).toBe('Turma de grupo tem de 2 a 50 vagas.')
    expect(slotFormError({ ...form, capacity: '3' }, 4)).toBe('Este horário já tem 4 alunos: as vagas não podem ser menos que isso.')
    expect(slotFormError({ ...form, capacity: '4' }, 4)).toBeNull()
    expect(slotFormError({ ...form, kind: 'individual' }, 2)).toBe('Este horário já tem 2 alunos: as vagas não podem ser menos que isso.')
  })

  it('sends one spot for an individual slot and numbers for the rest', () => {
    expect(slotRequest({ ...slotFormFrom(slot), kind: 'individual', capacity: '6' })).toEqual({
      teacherId: 3,
      roomId: 2,
      weekday: 3,
      startTime: '16:00',
      durationMin: 50,
      kind: 'individual',
      capacity: 1,
      active: true,
    })
    expect(slotRequest(slotFormFrom(slot)).capacity).toBe(6)
  })

  it('keeps an unusual duration in the options', () => {
    expect(durationOptions(40)).toContain(40)
    expect(durationOptions(60)).toEqual([30, 45, 50, 60, 75, 90, 120])
  })
})
