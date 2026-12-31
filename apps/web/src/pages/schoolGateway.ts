import type { ApiClient } from '../api/apiClient'

export interface SchoolSettings {
  id: number
  name: string
  cnpj: string | null
  city: string | null
  phone: string | null
  pixKey: string | null
  defaultPayoutPercentage: number
  accentColor: string | null
}

export type SaveSchoolSettings = Omit<SchoolSettings, 'id'>

export type SchoolProfile = Pick<SchoolSettings, 'name' | 'city' | 'phone' | 'accentColor'>

export const LOGO_TYPES = ['image/png', 'image/jpeg', 'image/webp']
export const LOGO_MAX_BYTES = 256 * 1024

export function logoProblem(file: { type: string; size: number }): string | null {
  if (!LOGO_TYPES.includes(file.type)) return 'Use um logo em PNG, JPEG ou WebP.'
  if (file.size > LOGO_MAX_BYTES) return 'O logo pode ter até 256 KB. Escolha uma imagem menor.'
  return null
}

export class SchoolGateway {
  constructor(private readonly api: ApiClient) {}

  settings(): Promise<SchoolSettings> {
    return this.api.get('/school')
  }

  save(settings: SaveSchoolSettings): Promise<SchoolSettings> {
    return this.api.put('/school', settings)
  }

  saveProfile(profile: SchoolProfile): Promise<SchoolSettings> {
    return this.api.put('/school/profile', profile)
  }

  logo(): Promise<Blob | null> {
    return this.api.getBlob('/school/logo')
  }

  saveLogo(file: Blob): Promise<void> {
    return this.api.putBlob('/school/logo', file)
  }

  removeLogo(): Promise<void> {
    return this.api.delete('/school/logo')
  }
}
