import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { AccountPanel } from './AccountPanel'

const setActiveRole = vi.fn()
const signOut = vi.fn()
const renameSelf = vi.fn()
let roles: ('owner' | 'teacher')[] = ['owner', 'teacher']

vi.mock('../auth/AuthProvider', () => ({
  useAuth: () => ({
    profile: { name: 'Gildo', roles, schoolName: 'Minha escola' },
    activeRole: 'owner',
    setActiveRole,
    renameSelf,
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

  it('renames the user from the card and closes the window on success', async () => {
    renameSelf.mockResolvedValue(null)
    render(<AccountPanel variant="card" />)
    fireEvent.click(screen.getByText('Mudar meu nome'))
    fireEvent.change(screen.getByLabelText(/Nome/), { target: { value: '  Gildo Cordeiro ' } })
    fireEvent.click(screen.getByText('Salvar'))
    await waitFor(() => expect(renameSelf).toHaveBeenCalledWith('Gildo Cordeiro'))
    await waitFor(() => expect(screen.queryByText('Salvar')).toBeNull())
  })

  it('refuses a blank name without calling the API, and shows an API refusal', async () => {
    render(<AccountPanel variant="card" />)
    fireEvent.click(screen.getByText('Mudar meu nome'))
    fireEvent.change(screen.getByLabelText(/Nome/), { target: { value: '   ' } })
    fireEvent.click(screen.getByText('Salvar'))
    expect(await screen.findByText('Informe seu nome.')).toBeTruthy()
    expect(renameSelf).not.toHaveBeenCalled()
    renameSelf.mockResolvedValue('Não foi possível salvar o nome. Verifique a internet.')
    fireEvent.change(screen.getByLabelText(/Nome/), { target: { value: 'Gildo' } })
    fireEvent.click(screen.getByText('Salvar'))
    expect(await screen.findByText('Não foi possível salvar o nome. Verifique a internet.')).toBeTruthy()
  })
})
