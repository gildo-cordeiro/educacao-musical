import type { Slot } from '../pages/slotsGateway'

export interface PlanOption {
  id: number
  name: string
  classesPerWeek: number
  drumsPrice: number
  standardPrice: number
}

export interface InstrumentOption {
  id: number
  name: string
  priceTier: 'drums' | 'standard'
}

export function suggestedFee(plan: PlanOption | undefined, instrument: InstrumentOption | undefined): number | null {
  if (!plan || !instrument) return null
  return instrument.priceTier === 'drums' ? plan.drumsPrice : plan.standardPrice
}

export function eligibleSlots(slots: Slot[], teacherId: number | null, enrollmentId: number | null): Slot[] {
  if (teacherId === null) return []
  return slots.filter((slot) => {
    if (slot.teacherId !== teacherId || !slot.active) return false
    const mine = slot.students.some((student) => student.enrollmentId === enrollmentId)
    return mine || slot.students.length < slot.capacity
  })
}

export function parseMoneyInput(text: string): number | null {
  const normalized = text.includes(',') ? text.replace(/\./g, '').replace(',', '.') : text
  const value = Number(normalized.replace(/[^\d.]/g, ''))
  return normalized.trim() === '' || Number.isNaN(value) ? null : value
}

export function formatMoneyInput(value: number): string {
  return value.toLocaleString('pt-BR', { minimumFractionDigits: 2, maximumFractionDigits: 2 })
}

export function dayOfMonth(isoDate: string): number {
  return Number(isoDate.split('-')[2] ?? 1)
}
