import type { ApiClient } from '../api/apiClient'
import { slotLabel } from '../lib/schedule'

export interface SlotStudent {
  enrollmentId: number
  studentId: number
  studentName: string
}

export interface Slot {
  id: number
  teacherId: number
  teacherName: string
  roomId: number
  roomName: string
  weekday: number
  startTime: string
  durationMin: number
  kind: 'individual' | 'group'
  capacity: number
  active: boolean
  students: SlotStudent[]
}

export interface SaveSlot {
  teacherId: number
  roomId: number
  weekday: number
  startTime: string
  durationMin: number
  kind: 'individual' | 'group'
  capacity: number
  active: boolean
}

export type SlotSituation = 'free' | 'full' | 'inactive'

export class SlotsGateway {
  constructor(private readonly api: ApiClient) {}

  async list(): Promise<Slot[]> {
    const response = await this.api.get<{ slots: Slot[] }>('/slots')
    return response.slots
  }

  save(id: number | null, body: SaveSlot): Promise<{ id: number }> {
    return id === null ? this.api.post('/slots', body) : this.api.put(`/slots/${id}`, body)
  }

  async remove(id: number): Promise<void> {
    await this.api.delete(`/slots/${id}`)
  }
}

export function situationOf(slot: Slot): SlotSituation {
  if (!slot.active) return 'inactive'
  return slot.students.length >= slot.capacity ? 'full' : 'free'
}

export function kindText(slot: Slot): string {
  return slot.kind === 'individual' ? 'Individual' : `Grupo · ${slot.students.length} de ${slot.capacity} vagas`
}

export function studentsText(slot: Slot): string {
  if (slot.students.length === 0) return 'Livre'
  const names = slot.students.map((student) => student.studentName)
  return slot.kind === 'group' && names.length > 3 ? `${names.length} alunos` : names.join(', ')
}

export function slotTitle(slot: Slot): string {
  return slotLabel(slot.weekday, slot.startTime)
}

export function filterSlots(slots: Slot[], teacherId: number | null, showInactive: boolean): Slot[] {
  return slots.filter((slot) => (showInactive || slot.active) && (teacherId === null || slot.teacherId === teacherId))
}
