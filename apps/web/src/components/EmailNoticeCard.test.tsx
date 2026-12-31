import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { MemoryRouter } from 'react-router'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { EmailNoticeCard, isDismissed } from './EmailNoticeCard'

const auth = vi.hoisted(() => ({ value: {} as Record<string, unknown> }))
vi.mock('../auth/AuthProvider', () => ({ useAuth: () => auth.value }))

beforeEach(() => localStorage.clear())
afterEach(cleanup)

function show(email: { email: string | null; confirmed: boolean; viaPhone: boolean }) {
  auth.value = { api: { get: async () => email }, session: { user: { id: 'u1' } } }
  render(
    <MemoryRouter>
      <EmailNoticeCard />
    </MemoryRouter>,
  )
}

describe('EmailNoticeCard', () => {
  it('asks a phone login without e-mail to register one', async () => {
    show({ email: null, confirmed: false, viaPhone: true })
    expect(await screen.findByText('Cadastre um e-mail para poder recuperar a sua senha')).toBeTruthy()
    expect(screen.getByRole('link', { name: 'Cadastrar e-mail' }).getAttribute('href')).toBe('/perfil')
  })

  it('reminds to confirm an e-mail that was not confirmed yet', async () => {
    show({ email: 'ana@exemplo.com', confirmed: false, viaPhone: true })
    expect(await screen.findByText('Falta confirmar o seu e-mail')).toBeTruthy()
  })

  it('stays out of the way for an e-mail login and for a confirmed e-mail', async () => {
    show({ email: 'ana@exemplo.com', confirmed: true, viaPhone: true })
    await waitFor(() => expect(screen.queryByLabelText('E-mail da conta')).toBeNull())
    cleanup()
    show({ email: 'ana@exemplo.com', confirmed: true, viaPhone: false })
    await waitFor(() => expect(screen.queryByLabelText('E-mail da conta')).toBeNull())
  })

  it('hides after "Agora não" and remembers it', async () => {
    show({ email: null, confirmed: false, viaPhone: true })
    fireEvent.click(await screen.findByText('Agora não'))
    expect(screen.queryByLabelText('E-mail da conta')).toBeNull()
    cleanup()
    show({ email: null, confirmed: false, viaPhone: true })
    await waitFor(() => expect(screen.queryByLabelText('E-mail da conta')).toBeNull())
  })
})

describe('isDismissed', () => {
  const now = Date.UTC(2026, 11, 31)

  it('is quiet for 30 days', () => {
    expect(isDismissed(String(now - 29 * 86_400_000), now)).toBe(true)
    expect(isDismissed(String(now - 31 * 86_400_000), now)).toBe(false)
  })

  it('shows when nothing was stored or the value is not a time', () => {
    expect(isDismissed(null, now)).toBe(false)
    expect(isDismissed('abc', now)).toBe(false)
  })
})
