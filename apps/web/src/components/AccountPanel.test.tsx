import { cleanup, fireEvent, render, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { AccountPanel } from './AccountPanel'

const setActiveRole = vi.fn()
const signOut = vi.fn()
const navigate = vi.fn()
let roles: ('owner' | 'teacher')[] = ['owner', 'teacher']

vi.mock('react-router', () => ({ useNavigate: () => navigate }))
vi.mock('../auth/AuthProvider', () => ({
  useAuth: () => ({
    profile: { name: 'Gildo', roles, schoolName: 'Minha escola' },
    activeRole: 'owner',
    setActiveRole,
    signOut,
  }),
}))

afterEach(() => {
  cleanup()
  vi.clearAllMocks()
  roles = ['owner', 'teacher']
})

describe('AccountPanel', () => {
  it('offers the profile switch in the card and applies the chosen profile', () => {
    render(<AccountPanel variant="card" />)
    fireEvent.click(screen.getByText('Trocar perfil'))
    fireEvent.click(screen.getByText('Professor'))
    expect(setActiveRole).toHaveBeenCalledWith('teacher')
  })

  it('hides the profile switch when there is only one profile', () => {
    roles = ['owner']
    render(<AccountPanel variant="card" />)
    expect(screen.queryByText('Trocar perfil')).toBeNull()
  })

  it('signs out from the card', () => {
    render(<AccountPanel variant="card" />)
    fireEvent.click(screen.getByText('Sair'))
    expect(signOut).toHaveBeenCalled()
  })

  it('opens the profile page from the card', () => {
    render(<AccountPanel variant="card" />)
    fireEvent.click(screen.getByText('Meu perfil'))
    expect(navigate).toHaveBeenCalledWith('/perfil')
  })
})
