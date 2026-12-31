import { cleanup, render, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { SchoolPage } from './SchoolPage'

const auth = vi.hoisted(() => ({ value: {} as unknown }))
vi.mock('../auth/AuthProvider', () => ({ useAuth: () => auth.value }))

afterEach(cleanup)

const settings = {
  id: 1,
  name: 'Escola Teste',
  cnpj: '11444777000161',
  city: 'Fortaleza',
  phone: '85999990000',
  pixKey: null,
  defaultPayoutPercentage: 0,
  accentColor: null,
}

function show(activeRole: string) {
  const api = {
    get: vi.fn(async () => settings),
    getBlob: vi.fn(async () => null),
  }
  auth.value = { api, profile: { name: 'Rodrigo' }, activeRole }
  render(<SchoolPage />)
}

describe('SchoolPage', () => {
  it('shows the administrator every field', async () => {
    show('owner')
    await screen.findByDisplayValue('Escola Teste')
    expect(screen.getByLabelText('CNPJ')).toBeTruthy()
    expect(screen.getByLabelText('Chave Pix')).toBeTruthy()
    expect(screen.getByLabelText(/Repasse padrão/)).toBeTruthy()
  })

  it('gives a teacher the name, city and phone only, never the CNPJ, the Pix key or the payout', async () => {
    show('teacher')
    await screen.findByDisplayValue('Escola Teste')
    expect(screen.getByLabelText('Cidade')).toBeTruthy()
    expect(screen.queryByLabelText('CNPJ')).toBeNull()
    expect(screen.queryByLabelText('Chave Pix')).toBeNull()
    expect(screen.queryByLabelText(/Repasse padrão/)).toBeNull()
  })
})
