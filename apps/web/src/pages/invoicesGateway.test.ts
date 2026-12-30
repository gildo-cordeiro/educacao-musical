import { describe, expect, it, vi } from 'vitest'
import type { ApiClient } from '../api/apiClient'
import { InvoicesGateway } from './invoicesGateway'

describe('InvoicesGateway', () => {
  it('asks the API for the month as yyyy-MM, the format it accepts', async () => {
    const get = vi.fn(async () => ({ invoices: [] }))
    await new InvoicesGateway({ get } as unknown as ApiClient).list('2026-12-01')
    expect(get).toHaveBeenCalledWith('/invoices?month=2026-12')
  })

  it('generates the month with the same format', async () => {
    const post = vi.fn(async () => ({ created: 0 }))
    await new InvoicesGateway({ post } as unknown as ApiClient).generate('2026-12-01')
    expect(post).toHaveBeenCalledWith('/invoices/generate?month=2026-12')
  })
})
