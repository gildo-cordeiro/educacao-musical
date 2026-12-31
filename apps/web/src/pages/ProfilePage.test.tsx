import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { MemoryRouter } from 'react-router'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { ProfilePage } from './ProfilePage'

const auth = vi.hoisted(() => ({ value: {} as Record<string, unknown> }))
vi.mock('../auth/AuthProvider', () => ({ useAuth: () => auth.value }))

afterEach(cleanup)

interface Options {
  login: string
  email?: { email: string | null; confirmed: boolean; viaPhone: boolean }
  changePassword?: (current: string, next: string) => Promise<string | null>
  changePhone?: (phone: string, password: string) => Promise<string | null>
  saveEmail?: (email: string, password: string) => Promise<string | null>
  renameSelf?: (name: string) => Promise<string | null>
}

function show(options: Options) {
  const email = options.email ?? { email: null, confirmed: false, viaPhone: options.login.endsWith('@tel.invalid') }
  auth.value = {
    api: { get: vi.fn(async () => email) },
    profile: { name: 'Gildo Cordeiro', schoolName: 'Educação Musical' },
    activeRole: 'owner',
    session: { user: { email: options.login } },
    renameSelf: options.renameSelf ?? vi.fn(async () => null),
    changePassword: options.changePassword ?? vi.fn(async () => null),
    changePhone: options.changePhone ?? vi.fn(async () => null),
    saveEmail: options.saveEmail ?? vi.fn(async () => null),
  }
  render(
    <MemoryRouter>
      <ProfilePage />
    </MemoryRouter>,
  )
}

describe('ProfilePage', () => {
  it('shows the phone login, the contact e-mail and whether it is confirmed', async () => {
    show({ login: '5585987654321@tel.invalid', email: { email: 'ana@exemplo.com', confirmed: false, viaPhone: true } })
    expect(await screen.findByText('ana@exemplo.com')).toBeTruthy()
    expect(screen.getByText('(85) 98765-4321')).toBeTruthy()
    expect(screen.getByText('Falta confirmar')).toBeTruthy()
  })

  it('offers to register an e-mail when there is none', async () => {
    show({ login: '5585987654321@tel.invalid' })
    expect(await screen.findByText('Nenhum e-mail cadastrado')).toBeTruthy()
    expect(screen.getByText('Cadastrar')).toBeTruthy()
  })

  it('shows the e-mail login as the e-mail and has no phone row', async () => {
    show({ login: 'gildo@exemplo.com', email: { email: 'gildo@exemplo.com', confirmed: true, viaPhone: false } })
    expect(await screen.findByText('gildo@exemplo.com')).toBeTruthy()
    expect(screen.getByText('É o seu login.')).toBeTruthy()
    expect(screen.queryByText('Celular')).toBeNull()
  })

  it('changes the name', async () => {
    const renameSelf = vi.fn(async () => null)
    show({ login: 'gildo@exemplo.com', renameSelf })
    await screen.findByText('Gildo Cordeiro')
    fireEvent.click(screen.getByRole('button', { name: 'Mudar nome' }))
    fireEvent.change(screen.getByLabelText(/Nome/), { target: { value: ' Gildo C. ' } })
    fireEvent.click(screen.getByText('Salvar'))
    await waitFor(() => expect(renameSelf).toHaveBeenCalledWith('Gildo C.'))
  })

  it('refuses a blank name', async () => {
    const renameSelf = vi.fn(async () => null)
    show({ login: 'gildo@exemplo.com', renameSelf })
    fireEvent.click(await screen.findByRole('button', { name: 'Mudar nome' }))
    fireEvent.change(screen.getByLabelText(/Nome/), { target: { value: '   ' } })
    fireEvent.click(screen.getByText('Salvar'))
    expect(await screen.findByText('Informe seu nome.')).toBeTruthy()
    expect(renameSelf).not.toHaveBeenCalled()
  })

  it('changes the phone only with the current password', async () => {
    const changePhone = vi.fn(async () => null)
    show({ login: '5585987654321@tel.invalid', changePhone })
    await screen.findByText('(85) 98765-4321')
    fireEvent.click(screen.getByRole('button', { name: 'Mudar celular' }))
    fireEvent.change(screen.getByLabelText(/Novo celular/), { target: { value: '85 91234-5678' } })
    fireEvent.click(screen.getByText('Salvar'))
    expect((await screen.findByRole('alert')).textContent).toBe('Digite a sua senha atual.')
    expect(changePhone).not.toHaveBeenCalled()
    fireEvent.change(screen.getByLabelText('Sua senha atual'), { target: { value: 'segredo' } })
    fireEvent.click(screen.getByText('Salvar'))
    await waitFor(() => expect(changePhone).toHaveBeenCalledWith('(85) 91234-5678', 'segredo'))
  })

  it('refuses a phone without area code', async () => {
    const changePhone = vi.fn(async () => null)
    show({ login: '5585987654321@tel.invalid', changePhone })
    await screen.findByText('(85) 98765-4321')
    fireEvent.click(screen.getByRole('button', { name: 'Mudar celular' }))
    fireEvent.change(screen.getByLabelText(/Novo celular/), { target: { value: '12345' } })
    fireEvent.change(screen.getByLabelText('Sua senha atual'), { target: { value: 'segredo' } })
    fireEvent.click(screen.getByText('Salvar'))
    expect((await screen.findByRole('alert')).textContent).toBe('Informe o celular com DDD.')
    expect(changePhone).not.toHaveBeenCalled()
  })

  it('sends the confirmation link when the e-mail changes', async () => {
    const saveEmail = vi.fn(async () => null)
    show({ login: '5585987654321@tel.invalid', saveEmail })
    fireEvent.click(await screen.findByRole('button', { name: 'Cadastrar e-mail' }))
    fireEvent.change(screen.getByLabelText(/E-mail \*/), { target: { value: 'Ana@Exemplo.com' } })
    fireEvent.change(screen.getByLabelText('Sua senha atual'), { target: { value: 'segredo' } })
    fireEvent.click(screen.getByText('Enviar link'))
    await screen.findByText('Confira o seu e-mail')
    expect(saveEmail).toHaveBeenCalledWith('Ana@Exemplo.com', 'segredo')
    expect(screen.getByText(/Enviamos um link para ana@exemplo.com/)).toBeTruthy()
  })

  it('warns that an e-mail login only changes after the link', async () => {
    show({ login: 'gildo@exemplo.com', email: { email: 'gildo@exemplo.com', confirmed: true, viaPhone: false } })
    await screen.findByText('gildo@exemplo.com')
    fireEvent.click(screen.getByRole('button', { name: 'Mudar e-mail' }))
    expect(screen.getByText(/o login só muda depois que você tocar nele/)).toBeTruthy()
  })

  it('shows the refusal of a wrong current password', async () => {
    show({ login: 'gildo@exemplo.com', saveEmail: async () => 'A senha atual não confere.' })
    await screen.findByText('gildo@exemplo.com')
    fireEvent.click(screen.getByRole('button', { name: 'Mudar e-mail' }))
    fireEvent.change(screen.getByLabelText(/E-mail \*/), { target: { value: 'novo@exemplo.com' } })
    fireEvent.change(screen.getByLabelText('Sua senha atual'), { target: { value: 'errada' } })
    fireEvent.click(screen.getByText('Enviar link'))
    expect((await screen.findByRole('alert')).textContent).toBe('A senha atual não confere.')
  })

  it('changes the password after checking the new one', async () => {
    const changePassword = vi.fn(async () => null)
    show({ login: 'gildo@exemplo.com', changePassword })
    await screen.findByText('gildo@exemplo.com')
    fireEvent.click(screen.getByRole('button', { name: 'Mudar senha' }))
    fireEvent.change(screen.getByLabelText('Senha atual'), { target: { value: 'antiga1' } })
    fireEvent.change(screen.getByLabelText('Senha nova'), { target: { value: '123456' } })
    fireEvent.change(screen.getByLabelText('Repetir a senha nova'), { target: { value: '654321' } })
    fireEvent.click(screen.getByText('Salvar senha'))
    expect((await screen.findByRole('alert')).textContent).toBe('As senhas não são iguais.')
    expect(changePassword).not.toHaveBeenCalled()
    fireEvent.change(screen.getByLabelText('Repetir a senha nova'), { target: { value: '123456' } })
    fireEvent.click(screen.getByText('Salvar senha'))
    await waitFor(() => expect(changePassword).toHaveBeenCalledWith('antiga1', '123456'))
  })
})
