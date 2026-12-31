import { cleanup, fireEvent, render, screen } from '@testing-library/react'
import { MemoryRouter } from 'react-router'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { LeadsPage } from './LeadsPage'

const auth = vi.hoisted(() => ({ value: {} as unknown }))
vi.mock('../auth/AuthProvider', () => ({ useAuth: () => auth.value }))

afterEach(cleanup)

const OWNER_ONLY = ['/teachers']

function fakeApi(requested: string[]) {
  return {
    get: async (path: string) => {
      requested.push(path)
      if (OWNER_ONLY.includes(path)) throw new Error('Você não tem permissão para isso.')
      if (path === '/leads') {
        return {
          leads: [
            { id: 1, name: 'Paulo Lima', phone: null, instrumentId: 1, instrumentName: 'Violão', teacherId: 4, teacherName: 'Rodrigo', trialClassAt: '2099-12-30T15:00:00-03:00', status: 'scheduled', studentId: null },
          ],
        }
      }
      if (path === '/instruments') return { instruments: [{ id: 1, name: 'Violão', priceTier: 'standard' }] }
      throw new Error(`unexpected ${path}`)
    },
  }
}

function show(role: 'owner' | 'teacher', requested: string[], granted: string[] = ['trial_result']) {
  const can = (permission: string) => role === 'owner' || granted.includes(permission)
  auth.value = { api: fakeApi(requested), profile: { name: 'Rodrigo', roles: [role] }, activeRole: role, can }
  render(
    <MemoryRouter>
      <LeadsPage />
    </MemoryRouter>,
  )
}

describe('LeadsPage', () => {
  it('shows the teacher their trial classes without asking for the owner-only teachers list', async () => {
    const requested: string[] = []
    show('teacher', requested)
    expect(await screen.findByText('Paulo Lima')).toBeTruthy()
    expect(screen.getByText('Minhas aulas experimentais')).toBeTruthy()
    expect(requested).not.toContain('/teachers')
  })

  it('gives the teacher no way to register a lead until the admin allows it', async () => {
    show('teacher', [])
    await screen.findByText('Paulo Lima')
    expect(screen.queryByText('Novo interessado')).toBeNull()
    expect(screen.queryByRole('button', { name: 'Editar Paulo Lima' })).toBeNull()
  })

  it('lets the teacher register and edit their own leads without choosing a teacher or deleting', async () => {
    show('teacher', [], ['leads_manage'])
    await screen.findByText('Paulo Lima')
    expect(screen.queryByText('Registrar resultado')).toBeNull()
    fireEvent.click(screen.getByRole('button', { name: 'Editar Paulo Lima' }))
    expect(await screen.findByText('Editar interessado')).toBeTruthy()
    expect(screen.queryByText('Professor')).toBeNull()
    expect(screen.queryByText('Resultado')).toBeNull()
    expect(screen.queryByText('Excluir interessado')).toBeNull()
  })
})
