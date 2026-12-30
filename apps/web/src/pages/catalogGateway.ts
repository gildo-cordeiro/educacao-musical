import type { ApiClient } from '../api/apiClient'
import type { InstrumentOption, PlanOption } from '../lib/enrollmentForm'

export interface TeacherOption {
  id: number
  name: string
  active: boolean
  instruments: { id: number; name: string }[]
}

export interface Room {
  id: number
  name: string
}

export interface SaveInstrument {
  name: string
  priceTier: 'drums' | 'standard'
}

export interface SaveRoom {
  name: string
}

export interface SavePlan {
  name: string
  classesPerWeek: number
  drumsPrice: number
  standardPrice: number
}

export class CatalogGateway {
  constructor(private readonly api: ApiClient) {}

  async instruments(): Promise<InstrumentOption[]> {
    return (await this.api.get<{ instruments: InstrumentOption[] }>('/instruments')).instruments
  }

  async rooms(): Promise<Room[]> {
    return (await this.api.get<{ rooms: Room[] }>('/rooms')).rooms
  }

  async plans(): Promise<PlanOption[]> {
    return (await this.api.get<{ plans: PlanOption[] }>('/plans')).plans
  }

  async teachers(): Promise<TeacherOption[]> {
    return (await this.api.get<{ teachers: TeacherOption[] }>('/teachers')).teachers
  }

  removeInstrument(id: number): Promise<void> {
    return this.api.delete(`/instruments/${id}`)
  }

  removeRoom(id: number): Promise<void> {
    return this.api.delete(`/rooms/${id}`)
  }

  removePlan(id: number): Promise<void> {
    return this.api.delete(`/plans/${id}`)
  }

  saveInstrument(id: number | null, body: SaveInstrument): Promise<{ id: number }> {
    return id === null ? this.api.post('/instruments', body) : this.api.put(`/instruments/${id}`, body)
  }

  saveRoom(id: number | null, body: SaveRoom): Promise<{ id: number }> {
    return id === null ? this.api.post('/rooms', body) : this.api.put(`/rooms/${id}`, body)
  }

  savePlan(id: number | null, body: SavePlan): Promise<{ id: number }> {
    return id === null ? this.api.post('/plans', body) : this.api.put(`/plans/${id}`, body)
  }
}
