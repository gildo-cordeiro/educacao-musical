import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { SchoolPage } from './SchoolPage'
import type { SchoolSettings } from './schoolGateway'

const auth = vi.hoisted(() => ({ value: {} as unknown }))
vi.mock('../auth/AuthProvider', () => ({ useAuth: () => auth.value }))

afterEach(cleanup)

const settings: SchoolSettings = {
  id: 1,
  name: 'Escola Teste',
  cnpj: '11444777000161',
  city: 'Fortaleza',
  phone: '85999990000',
  pixKey: null,
  defaultPayoutPercentage: 0,
  accentColor: null,
}

function show(activeRole: string, loaded = settings) {
  const api = {
    get: vi.fn(async () => loaded),
    put: vi.fn(async () => loaded),
    getBlob: vi.fn(async () => null),
  }
  auth.value = { api, profile: { name: 'Rodrigo' }, activeRole }
  render(<SchoolPage />)
  return api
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

  it('saves only the profile for a teacher, even when the school has no CNPJ', async () => {
    const api = show('teacher', { ...settings, cnpj: null })
    await screen.findByDisplayValue('Escola Teste')
    fireEvent.click(screen.getByRole('button', { name: 'Salvar' }))
    await waitFor(() => expect(api.put).toHaveBeenCalledTimes(1))
    expect(api.put).toHaveBeenCalledWith('/school/profile', { name: 'Escola Teste', city: 'Fortaleza', phone: '85999990000', accentColor: null })
  })

  it('saves everything for the administrator', async () => {
    const api = show('owner', { ...settings, defaultPayoutPercentage: 50 })
    await screen.findByDisplayValue('Escola Teste')
    fireEvent.click(screen.getByRole('button', { name: 'Salvar' }))
    await waitFor(() => expect(api.put).toHaveBeenCalledTimes(1))
    expect(api.put).toHaveBeenCalledWith('/school', expect.objectContaining({ cnpj: '11444777000161', defaultPayoutPercentage: 50 }))
  })
})
