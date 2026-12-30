import type { ApiClient } from '../api/apiClient'

export interface Teacher {
  id: number
  name: string
  phone: string | null
  pixKey: string | null
  payoutPercentage: number
  active: boolean
  hasLogin: boolean
  instruments: { id: number; name: string }[]
}

export interface SaveTeacher {
  name: string
  phone: string | null
  pixKey: string | null
  payoutPercentage: number
  active: boolean
  instrumentIds: number[]
}

export class TeachersGateway {
  constructor(private readonly api: ApiClient) {}

  async list(): Promise<Teacher[]> {
    return (await this.api.get<{ teachers: Teacher[] }>('/teachers')).teachers ?? []
  }

  remove(id: number): Promise<void> {
    return this.api.delete(`/teachers/${id}`)
  }

  save(id: number | null, body: SaveTeacher): Promise<{ id: number }> {
    return id === null ? this.api.post('/teachers', body) : this.api.put(`/teachers/${id}`, body)
  }

  invite(id: number, email: string): Promise<{ code: string | null }> {
    return this.api.post(`/teachers/${id}/invite`, { email, reset: true })
  }
}

export function instrumentsText(teacher: Teacher): string {
  return teacher.instruments.map((instrument) => instrument.name).join(' · ')
}
