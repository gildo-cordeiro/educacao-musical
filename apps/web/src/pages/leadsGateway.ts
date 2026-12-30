import type { ApiClient } from '../api/apiClient'
import type { Lead, LeadStatus } from '../lib/leads'

export interface SaveLead {
  name: string
  phone: string | null
  instrumentId: number | null
  teacherId: number | null
  trialClassAt: string
  status: Exclude<LeadStatus, 'enrolled'> | null
}

export class LeadsGateway {
  constructor(private readonly api: ApiClient) {}

  async list(): Promise<Lead[]> {
    const response = await this.api.get<{ leads: Lead[] }>('/leads')
    return response.leads
  }

  remove(id: number): Promise<void> {
    return this.api.delete(`/leads/${id}`)
  }

  save(id: number | null, lead: SaveLead): Promise<{ id: number }> {
    return id === null ? this.api.post('/leads', lead) : this.api.put(`/leads/${id}`, lead)
  }

  async setStatus(id: number, status: Exclude<LeadStatus, 'enrolled'>): Promise<void> {
    await this.api.put(`/leads/${id}/status`, { status })
  }

  async markEnrolled(id: number, studentId: number): Promise<void> {
    await this.api.put(`/leads/${id}/student`, { studentId })
  }
}
