import { cleanup, render, screen } from '@testing-library/react'
import { MemoryRouter, Route, Routes } from 'react-router'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { AppShell } from './AppShell'

let activeRole: string | null = 'teacher'
let profileError: string | null = null

vi.mock('../auth/AuthProvider', () => ({
  useAuth: () => ({
    profile: activeRole ? { name: 'Gildo', roles: ['owner', 'teacher'], schoolName: 'Escola' } : null,
    profileError,
    activeRole,
    setActiveRole: vi.fn(),
    signOut: vi.fn(),
  }),
}))

afterEach(() => {
  cleanup()
  activeRole = 'teacher'
  profileError = null
})

function renderAt(path: string) {
  return render(
    <MemoryRouter initialEntries={[path]}>
      <Routes>
        <Route element={<AppShell />}>
          <Route path="/repasses" element={<p>Tela de repasses</p>} />
          <Route path="/alunos" element={<p>Tela de alunos</p>} />
        </Route>
      </Routes>
    </MemoryRouter>,
  )
}

describe('AppShell', () => {
  it('sends a teacher away from an owner screen', () => {
    renderAt('/repasses')
    expect(screen.queryByText('Tela de repasses')).toBeNull()
  })

  it('lets the owner open that screen', () => {
    activeRole = 'owner'
    renderAt('/repasses')
    expect(screen.getByText('Tela de repasses')).toBeTruthy()
  })

  it('shows no screen until the profile is known', () => {
    activeRole = null
    renderAt('/alunos')
    expect(screen.queryByText('Tela de alunos')).toBeNull()
  })

  it('shows the screen when the profile failed, so it can say why', () => {
    activeRole = null
    profileError = 'Não foi possível carregar o seu perfil.'
    renderAt('/alunos')
    expect(screen.getByText('Tela de alunos')).toBeTruthy()
  })
})
