import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { MemoryRouter } from 'react-router'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { ForgotPasswordPage } from './ForgotPasswordPage'
import { InvitePage } from './InvitePage'
import { SetPasswordPage } from './SetPasswordPage'

const auth = vi.hoisted(() => ({ value: {} as Record<string, unknown> }))
vi.mock('../auth/AuthProvider', () => ({ useAuth: () => auth.value }))
vi.mock('../components/Logo', () => ({ Logo: () => <span>logo</span> }))

afterEach(cleanup)

function show(page: React.ReactElement, value: Record<string, unknown>) {
  auth.value = { session: null, ...value }
  render(<MemoryRouter>{page}</MemoryRouter>)
}

describe('ForgotPasswordPage', () => {
  it('refuses a phone login and explains the invite path', async () => {
    const requestPasswordReset = vi.fn(async () => null)
    show(<ForgotPasswordPage />, { requestPasswordReset })
    fireEvent.change(screen.getByLabelText('E-mail do seu login'), { target: { value: '85987654321' } })
    fireEvent.click(screen.getByText('Enviar link'))
    expect((await screen.findByRole('alert')).textContent).toBe('Informe o e-mail do seu login.')
    expect(requestPasswordReset).not.toHaveBeenCalled()
    expect(screen.getByText(/Recebi um convite/)).toBeTruthy()
  })

  it('sends the link and confirms the address', async () => {
    const requestPasswordReset = vi.fn(async () => null)
    show(<ForgotPasswordPage />, { requestPasswordReset })
    fireEvent.change(screen.getByLabelText('E-mail do seu login'), { target: { value: 'Ana@Exemplo.com' } })
    fireEvent.click(screen.getByText('Enviar link'))
    await screen.findByText('Confira o seu e-mail')
    expect(requestPasswordReset).toHaveBeenCalledWith('ana@exemplo.com')
    expect(screen.getByText('ana@exemplo.com')).toBeTruthy()
  })

  it('shows the failure', async () => {
    show(<ForgotPasswordPage />, { requestPasswordReset: async () => 'Muitos pedidos. Espere uma hora e tente de novo.' })
    fireEvent.change(screen.getByLabelText('E-mail do seu login'), { target: { value: 'a@b.com' } })
    fireEvent.click(screen.getByText('Enviar link'))
    expect((await screen.findByRole('alert')).textContent).toContain('Muitos pedidos')
  })
})

describe('InvitePage', () => {
  it('signs in with the phone login and the code digits', async () => {
    const acceptInvite = vi.fn(async () => null)
    show(<InvitePage />, { acceptInvite })
    fireEvent.change(screen.getByLabelText('Celular com DDD'), { target: { value: '85987654321' } })
    fireEvent.change(screen.getByLabelText('Código do convite'), { target: { value: '482 913' } })
    fireEvent.click(screen.getByText('Entrar'))
    await waitFor(() => expect(acceptInvite).toHaveBeenCalledWith('5585987654321@tel.invalid', '482913'))
  })

  it('asks for a valid phone and a code', async () => {
    const acceptInvite = vi.fn(async () => null)
    show(<InvitePage />, { acceptInvite })
    fireEvent.change(screen.getByLabelText('Celular com DDD'), { target: { value: '123' } })
    fireEvent.change(screen.getByLabelText('Código do convite'), { target: { value: 'abc' } })
    fireEvent.click(screen.getByText('Entrar'))
    expect((await screen.findByRole('alert')).textContent).toBe('Informe o celular com DDD.')
    expect(acceptInvite).not.toHaveBeenCalled()
  })
})

describe('SetPasswordPage', () => {
  it('checks the password before saving', async () => {
    const savePassword = vi.fn(async () => null)
    show(<SetPasswordPage />, { savePassword })
    const fields = screen.getAllByLabelText(/senha/i, { selector: 'input' })
    fireEvent.change(fields[0]!, { target: { value: '123456' } })
    fireEvent.change(fields[1]!, { target: { value: '654321' } })
    fireEvent.click(screen.getByText('Salvar senha'))
    expect((await screen.findByRole('alert')).textContent).toBe('As senhas não são iguais.')
    fireEvent.change(fields[1]!, { target: { value: '123456' } })
    fireEvent.click(screen.getByText('Salvar senha'))
    await waitFor(() => expect(savePassword).toHaveBeenCalledWith('123456'))
  })

  it('can show the password', () => {
    show(<SetPasswordPage />, { savePassword: async () => null })
    const field = screen.getAllByLabelText(/^Senha/, { selector: 'input' })[0] as HTMLInputElement
    expect(field.type).toBe('password')
    fireEvent.click(screen.getAllByText('Mostrar senha')[0]!)
    expect(field.type).toBe('text')
  })

  it('lets the person sign out instead of being stuck', () => {
    const signOut = vi.fn(async () => undefined)
    show(<SetPasswordPage />, { savePassword: async () => null, signOut })
    fireEvent.click(screen.getByText('Sair'))
    expect(signOut).toHaveBeenCalled()
  })
})
