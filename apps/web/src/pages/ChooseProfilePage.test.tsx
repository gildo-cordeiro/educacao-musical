import { cleanup, fireEvent, render, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { ChooseProfilePage } from './ChooseProfilePage'

const setActiveRole = vi.fn()
const signOut = vi.fn()

vi.mock('../auth/AuthProvider', () => ({
  useAuth: () => ({ profile: { name: 'Gildo Cordeiro', roles: ['owner', 'teacher'] }, setActiveRole, signOut }),
}))

afterEach(() => {
  cleanup()
  vi.clearAllMocks()
})

describe('ChooseProfilePage', () => {
  it('offers each profile the login holds and applies the chosen one', () => {
    render(<ChooseProfilePage />)
    expect(screen.getByText('Com qual perfil você quer entrar?')).toBeTruthy()
    expect(screen.getByText('Você entrou como Gildo. Pode trocar depois, pelo menu.')).toBeTruthy()
    expect(screen.getByText('Toda a escola')).toBeTruthy()
    fireEvent.click(screen.getByText('Professor'))
    expect(setActiveRole).toHaveBeenCalledWith('teacher')
  })

  it('lets the user sign out instead of choosing', () => {
    render(<ChooseProfilePage />)
    fireEvent.click(screen.getByText('Sair'))
    expect(signOut).toHaveBeenCalled()
  })
})
