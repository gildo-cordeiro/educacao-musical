import type { Enrollment } from '../pages/enrollmentsGateway'
import type { Slot } from '../pages/slotsGateway'
import type { Teacher } from '../pages/teachersGateway'
import type { InstrumentOption, PlanOption } from './enrollmentForm'

export interface InstrumentStats {
  students: number
  teachers: number
}

export interface RoomStats {
  slots: number
  students: number
  seats: number
}

export function instructorsOf(instrument: InstrumentOption, teachers: Teacher[]): Teacher[] {
  return teachers.filter((teacher) => teacher.active && teacher.instruments.some((item) => item.id === instrument.id))
}

export function instrumentNamesWithTier(instruments: InstrumentOption[], tier: InstrumentOption['priceTier']): string[] {
  return instruments.filter((item) => item.priceTier === tier).map((item) => item.name)
}

export function instrumentStats(instrument: InstrumentOption, enrollments: Enrollment[], teachers: Teacher[]): InstrumentStats {
  const students = new Set(enrollments.filter((item) => item.status === 'active' && item.instrumentId === instrument.id).map((item) => item.studentId))
  return { students: students.size, teachers: instructorsOf(instrument, teachers).length }
}

export function roomStats(roomId: number, slots: Slot[]): RoomStats {
  const own = slots.filter((slot) => slot.active && slot.roomId === roomId)
  return {
    slots: own.length,
    students: own.reduce((sum, slot) => sum + slot.students.length, 0),
    seats: own.reduce((sum, slot) => sum + slot.capacity, 0),
  }
}

export function planEnrollments(plan: PlanOption, enrollments: Enrollment[]): number {
  return enrollments.filter((item) => item.status === 'active' && item.planId === plan.id).length
}

export function priceLadder(instrument: InstrumentOption, plans: PlanOption[]): { classesPerWeek: number; price: number }[] {
  return [...plans]
    .sort((a, b) => a.classesPerWeek - b.classesPerWeek)
    .map((plan) => ({ classesPerWeek: plan.classesPerWeek, price: instrument.priceTier === 'drums' ? plan.drumsPrice : plan.standardPrice }))
}

export function plural(count: number, one: string, many: string): string {
  return `${count} ${count === 1 ? one : many}`
}
