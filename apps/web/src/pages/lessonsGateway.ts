import type { ApiClient } from '../api/apiClient'
import type { AttendanceStatus, Holiday, Lesson } from '../lib/lessons'

export interface LessonsOfPeriod {
  lessons: Lesson[]
  holidays: Holiday[]
}

export interface AttendanceMark {
  studentId: number
  status: AttendanceStatus | null
  note: string | null
}

export interface MakeupRequest {
  studentId: number
  date: string
  startTime: string
  roomId: number
}

export interface MoveRequest {
  date: string
  startTime: string
  roomId: number
}

export class LessonsGateway {
  constructor(private readonly api: ApiClient) {}

  list(from: string, to: string): Promise<LessonsOfPeriod> {
    return this.api.get<LessonsOfPeriod>(`/lessons?from=${from}&to=${to}`)
  }

  async saveRecord(id: number, report: string | null, attendance: AttendanceMark[]): Promise<void> {
    await this.api.put(`/lessons/${id}/record`, { report, attendance })
  }

  async setCancelled(id: number, cancelled: boolean): Promise<void> {
    await this.api.put(`/lessons/${id}/status`, { cancelled })
  }

  async scheduleMakeup(id: number, makeup: MakeupRequest): Promise<void> {
    await this.api.post(`/lessons/${id}/makeup`, makeup)
  }

  async unscheduleMakeup(id: number, studentId: number): Promise<void> {
    await this.api.delete(`/lessons/${id}/makeup/${studentId}`)
  }

  async move(id: number, request: MoveRequest): Promise<void> {
    await this.api.post(`/lessons/${id}/move`, request)
  }

  async undoMove(id: number): Promise<void> {
    await this.api.delete(`/lessons/${id}/move`)
  }

  async saveHoliday(date: string, name: string | null): Promise<void> {
    await this.api.put(`/holidays/${date}`, { name })
  }

  async deleteHoliday(date: string): Promise<void> {
    await this.api.delete(`/holidays/${date}`)
  }
}
