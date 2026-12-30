import { describe, expect, it, vi } from 'vitest'
import type { ApiClient } from '../api/apiClient'
import { logoProblem, SchoolGateway } from './schoolGateway'

describe('logoProblem', () => {
  it('accepts PNG, JPEG and WebP up to 256 KB', () => {
    expect(logoProblem({ type: 'image/png', size: 1000 })).toBeNull()
    expect(logoProblem({ type: 'image/webp', size: 256 * 1024 })).toBeNull()
  })

  it('refuses other types and large files', () => {
    expect(logoProblem({ type: 'image/gif', size: 1000 })).toBe('Use um logo em PNG, JPEG ou WebP.')
    expect(logoProblem({ type: 'image/png', size: 256 * 1024 + 1 })).toContain('256 KB')
  })
})

describe('SchoolGateway', () => {
  it('reads and saves the settings and the logo', async () => {
    const api = { get: vi.fn(async () => ({})), put: vi.fn(async () => ({})), delete: vi.fn(async () => undefined), getBlob: vi.fn(async () => null), putBlob: vi.fn(async () => undefined) }
    const gateway = new SchoolGateway(api as unknown as ApiClient)
    await gateway.settings()
    expect(api.get).toHaveBeenCalledWith('/school')
    const settings = { name: 'Escola', cnpj: null, city: null, phone: null, pixKey: null, defaultPayoutPercentage: 50, accentColor: null }
    await gateway.save(settings)
    expect(api.put).toHaveBeenCalledWith('/school', settings)
    const file = new Blob(['x'], { type: 'image/png' })
    await gateway.saveLogo(file)
    expect(api.putBlob).toHaveBeenCalledWith('/school/logo', file)
    await gateway.logo()
    await gateway.removeLogo()
    expect(api.delete).toHaveBeenCalledWith('/school/logo')
  })
})
