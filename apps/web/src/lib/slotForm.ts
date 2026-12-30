import { timeText } from './lessons'
import type { SaveSlot, Slot } from '../pages/slotsGateway'

export interface SlotFormState {
  teacherId: string
  roomId: string
  weekday: string
  startTime: string
  durationMin: string
  kind: 'individual' | 'group'
  capacity: string
  active: boolean
}

export const DEFAULT_DURATION = 60
export const MAX_GROUP_CAPACITY = 50

const DURATIONS = [30, 45, 50, 60, 75, 90, 120]

export function durationOptions(current?: number): number[] {
  return current && !DURATIONS.includes(current) ? [...DURATIONS, current].sort((a, b) => a - b) : DURATIONS
}

export function durationLabel(minutes: number): string {
  return `${minutes} minutos`
}

export function emptySlotForm(prefill: { weekday?: number; startTime?: string } = {}): SlotFormState {
  return {
    teacherId: '',
    roomId: '',
    weekday: String(prefill.weekday ?? 1),
    startTime: prefill.startTime ?? '16:00',
    durationMin: String(DEFAULT_DURATION),
    kind: 'individual',
    capacity: '1',
    active: true,
  }
}

export function slotFormFrom(slot: Slot): SlotFormState {
  return {
    teacherId: String(slot.teacherId),
    roomId: String(slot.roomId),
    weekday: String(slot.weekday),
    startTime: timeText(slot.startTime),
    durationMin: String(slot.durationMin),
    kind: slot.kind,
    capacity: String(slot.capacity),
    active: slot.active,
  }
}

export function slotFormError(form: SlotFormState, takenSpots: number): string | null {
  if (form.teacherId === '') return 'Escolha o professor.'
  if (form.roomId === '') return 'Escolha a sala.'
  if (!/^\d{2}:\d{2}$/.test(form.startTime)) return 'Informe o horário de início.'
  const capacity = form.kind === 'individual' ? 1 : Number(form.capacity)
  if (form.kind === 'group' && (!Number.isInteger(capacity) || capacity < 2 || capacity > MAX_GROUP_CAPACITY)) {
    return `Turma de grupo tem de 2 a ${MAX_GROUP_CAPACITY} vagas.`
  }
  if (capacity < takenSpots) return `Este horário já tem ${takenSpots} alunos: as vagas não podem ser menos que isso.`
  return null
}

export function slotRequest(form: SlotFormState): SaveSlot {
  return {
    teacherId: Number(form.teacherId),
    roomId: Number(form.roomId),
    weekday: Number(form.weekday),
    startTime: form.startTime,
    durationMin: Number(form.durationMin),
    kind: form.kind,
    capacity: form.kind === 'individual' ? 1 : Number(form.capacity),
    active: form.active,
  }
}
