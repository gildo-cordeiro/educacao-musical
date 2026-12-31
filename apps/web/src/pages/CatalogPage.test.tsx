import { cleanup, render, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { CatalogPage } from './CatalogPage'

const auth = vi.hoisted(() => ({ value: {} as unknown }))
vi.mock('../auth/AuthProvider', () => ({ useAuth: () => auth.value }))

afterEach(cleanup)

const lists: Record<string, unknown> = {
  '/instruments': { instruments: [{ id: 1, name: 'Violão', priceTier: 'standard' }] },
  '/rooms': { rooms: [{ id: 1, name: 'Sala 1' }] },
  '/plans': { plans: [{ id: 1, name: 'Plano 1x', classesPerWeek: 1, drumsPrice: 200, standardPrice: 180 }] },
  '/enrollments': { enrollments: [] },
  '/slots': { slots: [] },
  '/teachers': { teachers: [] },
}

function show(activeRole: string) {
  const get = vi.fn(async (path: string) => lists[path.split('?')[0] ?? ''])
  auth.value = { api: { get }, profile: { name: 'Rodrigo' }, activeRole }
  render(<CatalogPage />)
  return get
}

describe('CatalogPage', () => {
  it('shows the administrator the students and teachers of each instrument', async () => {
    const get = show('owner')
    await screen.findByText('Violão')
    expect(screen.getByText(/0 alunos · 0 professores/)).toBeTruthy()
    expect(get).toHaveBeenCalledWith(expect.stringContaining('/teachers'))
  })

  it('loads and shows a teacher only the three lists', async () => {
    const get = show('teacher')
    await screen.findByText('Violão')
    expect(screen.queryByText(/alunos · /)).toBeNull()
    const paths = get.mock.calls.map((call) => String(call[0]).split('?')[0])
    expect(paths.sort()).toEqual(['/instruments', '/plans', '/rooms'])
  })
})
