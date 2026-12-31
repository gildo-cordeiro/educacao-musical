import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { MemoryRouter } from 'react-router'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { ConfirmEmailPage } from './ConfirmEmailPage'
import { ForgotPasswordPage } from './ForgotPasswordPage'
import { InvitePage } from './InvitePage'
import { ResetPasswordPage } from './ResetPasswordPage'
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
  it('refuses a login that is neither an e-mail nor a phone with area code', async () => {
    const requestPasswordReset = vi.fn(async () => null)
    show(<ForgotPasswordPage />, { requestPasswordReset })
    fireEvent.change(screen.getByLabelText('E-mail ou celular'), { target: { value: '12345' } })
    fireEvent.click(screen.getByText('Enviar link'))
    expect((await screen.findByRole('alert')).textContent).toBe('Informe um e-mail ou um celular com DDD.')
    expect(requestPasswordReset).not.toHaveBeenCalled()
    expect(screen.getByText(/Recebi um convite/)).toBeTruthy()
  })

  it('sends the link for an e-mail and answers the same way', async () => {
    const requestPasswordReset = vi.fn(async () => null)
    show(<ForgotPasswordPage />, { requestPasswordReset })
    fireEvent.change(screen.getByLabelText('E-mail ou celular'), { target: { value: 'Ana@Exemplo.com' } })
    fireEvent.click(screen.getByText('Enviar link'))
    await screen.findByText('Confira o seu e-mail')
    expect(requestPasswordReset).toHaveBeenCalledWith('Ana@Exemplo.com')
    expect(screen.getByText(/Se este login tiver um e-mail cadastrado/)).toBeTruthy()
  })

  it('accepts a phone login', async () => {
    const requestPasswordReset = vi.fn(async () => null)
    show(<ForgotPasswordPage />, { requestPasswordReset })
    fireEvent.change(screen.getByLabelText('E-mail ou celular'), { target: { value: '(85) 98765-4321' } })
    fireEvent.click(screen.getByText('Enviar link'))
    await screen.findByText('Confira o seu e-mail')
    expect(requestPasswordReset).toHaveBeenCalledWith('(85) 98765-4321')
  })

  it('shows the failure', async () => {
    show(<ForgotPasswordPage />, { requestPasswordReset: async () => 'Muitos pedidos. Espere um pouco e tente de novo.' })
    fireEvent.change(screen.getByLabelText('E-mail ou celular'), { target: { value: 'a@b.com' } })
    fireEvent.click(screen.getByText('Enviar link'))
    expect((await screen.findByRole('alert')).textContent).toContain('Muitos pedidos')
  })
})

describe('ResetPasswordPage', () => {
  function showReset(search: string, confirmPasswordReset = vi.fn(async (_token: string, _password: string): Promise<string | null> => null)) {
    auth.value = { session: null, confirmPasswordReset }
    render(
      <MemoryRouter initialEntries={[`/redefinir-senha${search}`]}>
        <ResetPasswordPage />
      </MemoryRouter>,
    )
    return confirmPasswordReset
  }

  it('asks for a new link when the address has no token', () => {
    showReset('')
    expect(screen.getByText('Link incompleto')).toBeTruthy()
  })

  it('checks the two passwords before saving', async () => {
    const confirmPasswordReset = showReset('?token=abc')
    fireEvent.change(screen.getByLabelText('Nova senha'), { target: { value: '123456' } })
    fireEvent.change(screen.getByLabelText('Repetir a senha'), { target: { value: '654321' } })
    fireEvent.click(screen.getByText('Salvar senha'))
    expect((await screen.findByRole('alert')).textContent).toBe('As senhas não são iguais.')
    expect(confirmPasswordReset).not.toHaveBeenCalled()
  })

  it('saves the password with the token and offers to sign in', async () => {
    const confirmPasswordReset = showReset('?token=abc')
    fireEvent.change(screen.getByLabelText('Nova senha'), { target: { value: '123456' } })
    fireEvent.change(screen.getByLabelText('Repetir a senha'), { target: { value: '123456' } })
    fireEvent.click(screen.getByText('Salvar senha'))
    await screen.findByText('Senha alterada')
    expect(confirmPasswordReset).toHaveBeenCalledWith('abc', '123456')
    expect(screen.getByRole('link', { name: 'Entrar' }).getAttribute('href')).toBe('/entrar')
  })

  it('shows why it could not save', async () => {
    showReset('?token=abc', vi.fn(async () => 'Este link venceu ou já foi usado. Peça um novo.'))
    fireEvent.change(screen.getByLabelText('Nova senha'), { target: { value: '123456' } })
    fireEvent.change(screen.getByLabelText('Repetir a senha'), { target: { value: '123456' } })
    fireEvent.click(screen.getByText('Salvar senha'))
    expect((await screen.findByRole('alert')).textContent).toContain('venceu')
  })
})

describe('ConfirmEmailPage', () => {
  function showConfirm(search: string, confirmEmail = vi.fn(async (_token: string): Promise<string | null> => null)) {
    auth.value = { session: null, confirmEmail }
    render(
      <MemoryRouter initialEntries={[`/confirmar-email${search}`]}>
        <ConfirmEmailPage />
      </MemoryRouter>,
    )
    return confirmEmail
  }

  it('only confirms when the person taps the button', async () => {
    const confirmEmail = showConfirm('?token=abc')
    expect(confirmEmail).not.toHaveBeenCalled()
    fireEvent.click(screen.getByText('Confirmar e-mail', { selector: 'button' }))
    await screen.findByText('Pronto! Este e-mail já vale na sua conta.')
    expect(confirmEmail).toHaveBeenCalledWith('abc')
  })

  it('shows the refusal', async () => {
    showConfirm('?token=abc', vi.fn(async () => 'Este link venceu ou já foi usado. Peça um novo.'))
    fireEvent.click(screen.getByText('Confirmar e-mail', { selector: 'button' }))
    expect((await screen.findByRole('alert')).textContent).toContain('venceu')
  })

  it('explains a link without token', () => {
    showConfirm('')
    expect(screen.getByRole('alert').textContent).toContain('incompleto')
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
