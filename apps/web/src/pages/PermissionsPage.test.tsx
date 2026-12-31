import { cleanup, fireEvent, render, screen, waitFor, within } from '@testing-library/react'

import { afterEach, describe, expect, it, vi } from 'vitest'
import { ApiError } from '../api/apiClient'
import { PermissionsPage } from './PermissionsPage'

const auth = vi.hoisted(() => ({ value: {} as unknown }))
vi.mock('../auth/AuthProvider', () => ({ useAuth: () => auth.value }))

afterEach(cleanup)

const permissions = [
  { key: 'students_view_own', group: 'students', enabled: true, available: true },
  { key: 'own_payouts', group: 'finance', enabled: true, available: true },
  { key: 'payouts_per_student', group: 'finance', enabled: false, available: true },
  { key: 'students_create', group: 'students', enabled: false, available: false },
]

function show(put: (path: string, body: unknown) => Promise<unknown>) {
  const api = { get: vi.fn(async () => ({ permissions })), put: vi.fn(put) }
  auth.value = { api, profile: { name: 'Gildo', roles: ['owner'] }, activeRole: 'owner' }
  render(<PermissionsPage />)
  return api
}

describe('PermissionsPage', () => {
  it('counts the released actions and marks the unavailable ones as coming soon', async () => {
    show(async () => ({ permissions }))
    await screen.findByText('2 de 4 ações liberadas')
    const unavailable = screen.getAllByRole('switch').filter((item) => (item as HTMLButtonElement).disabled)
    expect(unavailable).toHaveLength(1)
    expect(screen.getAllByText('em breve')).toHaveLength(1)
  })

  it('saves the switch with the key and the new value', async () => {
    const api = show(async () => ({ permissions: permissions.map((item) => (item.key === 'payouts_per_student' ? { ...item, enabled: true } : item)) }))
    await screen.findByText('2 de 4 ações liberadas')
    const [toggle] = screen.getAllByRole('switch').filter((item) => item.getAttribute('aria-checked') === 'false' && !(item as HTMLButtonElement).disabled)
    fireEvent.click(toggle!)
    await waitFor(() => expect(api.put).toHaveBeenCalledWith('/permissions/teachers/payouts_per_student', { enabled: true }))
    await screen.findByText('3 de 4 ações liberadas')
  })

  it('puts the switch back and shows the message when saving fails', async () => {
    show(async () => {
      throw new ApiError(500, 'Falha no servidor.')
    })
    await screen.findByText('2 de 4 ações liberadas')
    const [toggle] = screen.getAllByRole('switch').filter((item) => item.getAttribute('aria-checked') === 'false' && !(item as HTMLButtonElement).disabled)
    fireEvent.click(toggle!)
    expect(await screen.findByRole('alert')).toBeTruthy()
    await waitFor(() => expect(screen.getByText('2 de 4 ações liberadas')).toBeTruthy())
    expect(within(document.body).getAllByRole('switch').filter((item) => item.getAttribute('aria-checked') === 'true')).toHaveLength(2)
  })
})
