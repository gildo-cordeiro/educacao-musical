import { act, cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { MemoryRouter } from 'react-router'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { EmailNoticeCard, isDismissed } from './EmailNoticeCard'

const auth = vi.hoisted(() => ({ value: {} as Record<string, unknown> }))
vi.mock('../auth/AuthProvider', () => ({ useAuth: () => auth.value }))

beforeEach(() => localStorage.clear())
afterEach(cleanup)

function show(email: { email: string | null; confirmed: boolean; viaPhone: boolean }) {
  const get = vi.fn(async () => email)
  auth.value = { api: { get }, session: { user: { id: 'u1' } } }
  render(
    <MemoryRouter>
      <EmailNoticeCard />
    </MemoryRouter>,
  )
  return get
}

async function settled(get: ReturnType<typeof vi.fn>) {
  await waitFor(() => expect(get).toHaveBeenCalled())
  await act(async () => {})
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

  it('stays out of the way for a confirmed e-mail', async () => {
    await settled(show({ email: 'ana@exemplo.com', confirmed: true, viaPhone: true }))
    expect(screen.queryByLabelText('E-mail da conta')).toBeNull()
  })

  it('stays out of the way for an e-mail login', async () => {
    await settled(show({ email: 'ana@exemplo.com', confirmed: false, viaPhone: false }))
    expect(screen.queryByLabelText('E-mail da conta')).toBeNull()
  })

  it('hides after "Agora não" and does not even ask again for 30 days', async () => {
    show({ email: null, confirmed: false, viaPhone: true })
    fireEvent.click(await screen.findByText('Agora não'))
    expect(screen.queryByLabelText('E-mail da conta')).toBeNull()
    cleanup()
    const get = show({ email: null, confirmed: false, viaPhone: true })
    await act(async () => {})
    expect(get).not.toHaveBeenCalled()
    expect(screen.queryByLabelText('E-mail da conta')).toBeNull()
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
