import type { ApiClient } from '../api/apiClient'
import { slotLabel } from '../lib/schedule'

export interface EnrollmentSlot {
  id: number
  weekday: number
  startTime: string
  durationMin: number
  roomName: string
}

export interface Enrollment {
  id: number
  studentId: number
  studentName: string
  instrumentId: number
  instrumentName: string
  teacherId: number
  teacherName: string
  planId: number
  planName: string
  classesPerWeek: number
  monthlyFee: number | null
  startDate: string
  dueDay: number
  status: 'active' | 'ended'
  slots: EnrollmentSlot[]
}

export interface SaveEnrollment {
  studentId: number
  instrumentId: number
  teacherId: number
  planId: number
  monthlyFee: number
  startDate: string
  dueDay: number
  status: 'active' | 'ended'
  slotIds: number[]
}

export interface FeeDifference {
  enrollmentId: number
  studentName: string
  instrumentName: string
  planName: string
  classesPerWeek: number
  currentFee: number
  planFee: number
}

export interface FeeReadjustmentSummary {
  enrollments: number
  openInvoices: number
  paidInvoicesKept: number
  monthlyBefore: number
  monthlyAfter: number
}

export class EnrollmentsGateway {
  constructor(private readonly api: ApiClient) {}

  async list(studentId?: number): Promise<Enrollment[]> {
    const query = studentId === undefined ? '' : `?studentId=${studentId}`
    const response = await this.api.get<{ enrollments: Enrollment[] }>(`/enrollments${query}`)
    return response.enrollments ?? []
  }

  create(enrollment: SaveEnrollment): Promise<{ id: number }> {
    return this.api.post('/enrollments', enrollment)
  }

  update(id: number, enrollment: SaveEnrollment): Promise<{ id: number }> {
    return this.api.put(`/enrollments/${id}`, enrollment)
  }

  async feeDifferences(): Promise<FeeDifference[]> {
    return (await this.api.get<{ differences: FeeDifference[] }>('/enrollments/fee-differences')).differences ?? []
  }

  previewReadjustment(fromMonth: string, enrollmentIds: number[]): Promise<FeeReadjustmentSummary> {
    return this.api.post('/enrollments/fee-readjustment/preview', { fromMonth, enrollmentIds })
  }

  readjustFees(fromMonth: string, enrollmentIds: number[]): Promise<FeeReadjustmentSummary> {
    return this.api.post('/enrollments/fee-readjustment', { fromMonth, enrollmentIds })
  }

  remove(id: number): Promise<void> {
    return this.api.delete(`/enrollments/${id}`)
  }
}

export function scheduleOf(enrollment: Enrollment): string {
  return enrollment.slots.length === 0
    ? 'Sem horário'
    : enrollment.slots.map((slot) => slotLabel(slot.weekday, slot.startTime)).join(', ')
}

export function filterEnrollments(enrollments: Enrollment[], teacherId: number | null, showEnded: boolean): Enrollment[] {
  return enrollments.filter(
    (enrollment) => (showEnded || enrollment.status === 'active') && (teacherId === null || enrollment.teacherId === teacherId),
  )
}

export function teachersOf(enrollments: Enrollment[]): { id: number; name: string }[] {
  const teachers = new Map<number, string>()
  for (const enrollment of enrollments) teachers.set(enrollment.teacherId, enrollment.teacherName)
  return [...teachers.entries()]
    .map(([id, name]) => ({ id, name }))
    .sort((a, b) => a.name.localeCompare(b.name, 'pt-BR'))
}
