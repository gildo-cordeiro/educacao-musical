import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { MemoryRouter } from 'react-router'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { AccountPanel } from './AccountPanel'
import { NotificationsCard } from './NotificationsCard'

const remove = vi.fn()
let subscribed = true

vi.mock('../auth/AuthProvider', () => ({
  useAuth: () => ({
    api: { delete: remove },
    profile: { name: 'Gildo', roles: ['owner'], schoolName: 'Minha escola' },
    activeRole: 'owner',
    setActiveRole: vi.fn(),
    renameSelf: vi.fn(),
    signOut: vi.fn(),
  }),
}))

vi.mock('../lib/browserPush', () => ({
  pushSupported: () => true,
  isIos: () => false,
  currentSubscription: async () => (subscribed ? { endpoint: 'https://push.test/1', p256dh: 'a', auth: 'b' } : null),
  subscribeBrowser: vi.fn(),
  unsubscribeBrowser: async () => {
    subscribed = false
  },
}))

Object.defineProperty(globalThis, 'Notification', { value: { permission: 'granted' }, configurable: true })

afterEach(() => {
  cleanup()
  vi.clearAllMocks()
  subscribed = true
})

describe('NotificationsCard', () => {
  it('shows nothing once the notices are on', async () => {
    const { container } = render(<NotificationsCard teacher={false} />)
    await new Promise((resolve) => setTimeout(resolve, 20))
    expect(container.firstChild).toBeNull()
  })

  it('offers to turn the notices on while they are off', async () => {
    subscribed = false
    render(<NotificationsCard teacher={false} />)
    expect(await screen.findByText('Ativar avisos')).toBeTruthy()
  })

  it('lets the account panel turn the notices off, and then it stops offering that', async () => {
    render(
      <MemoryRouter>
        <AccountPanel variant="card" />
      </MemoryRouter>,
    )
    fireEvent.click(await screen.findByText('Desativar avisos'))
    await waitFor(() => expect(remove).toHaveBeenCalledWith('/push/subscription?endpoint=https%3A%2F%2Fpush.test%2F1'))
    await waitFor(() => expect(screen.queryByText('Desativar avisos')).toBeNull())
  })
})
