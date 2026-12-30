import type { ApiClient } from '../api/apiClient'
import type { InstrumentOption, PlanOption } from '../lib/enrollmentForm'

export interface TeacherOption {
  id: number
  name: string
  active: boolean
  instruments: { id: number; name: string }[]
}

export class CatalogGateway {
  constructor(private readonly api: ApiClient) {}

  async instruments(): Promise<InstrumentOption[]> {
    return (await this.api.get<{ instruments: InstrumentOption[] }>('/instruments')).instruments
  }

  async plans(): Promise<PlanOption[]> {
    return (await this.api.get<{ plans: PlanOption[] }>('/plans')).plans
  }

  async teachers(): Promise<TeacherOption[]> {
    return (await this.api.get<{ teachers: TeacherOption[] }>('/teachers')).teachers
  }
}
