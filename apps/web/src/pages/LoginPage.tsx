import { useState, type FormEvent } from 'react'
import { Navigate } from 'react-router'
import { useAuth } from '../auth/AuthProvider'
import { Logo } from '../components/Logo'
import { loginEmail } from '../lib/phone'

export function LoginPage() {
  const { session, signIn } = useAuth()
  const [login, setLogin] = useState('')
  const [password, setPassword] = useState('')
  const [error, setError] = useState<string | null>(null)
  const [loading, setLoading] = useState(false)

  if (session) return <Navigate to="/mensalidades" replace />

  async function submit(event: FormEvent) {
    event.preventDefault()
    const email = loginEmail(login)
    if (!email) {
      setError('Informe um e-mail ou um telefone com DDD.')
      return
    }
    setLoading(true)
    setError(await signIn(email, password))
    setLoading(false)
  }

  return (
    <main className="mx-auto flex min-h-dvh max-w-sm flex-col justify-center gap-6 p-6">
      <h1 className="m-0">
        <Logo size={56} />
        <span className="sr-only">Notare</span>
      </h1>
      <form onSubmit={submit} className="flex flex-col gap-4">
        <label className="flex flex-col gap-1">
          E-mail ou telefone
          <input
            className="rounded-xl border-[1.5px] border-ink bg-surface p-3"
            value={login}
            onChange={(event) => setLogin(event.target.value)}
            autoComplete="username"
          />
        </label>
        <label className="flex flex-col gap-1">
          Senha
          <input
            className="rounded-xl border-[1.5px] border-ink bg-surface p-3"
            type="password"
            value={password}
            onChange={(event) => setPassword(event.target.value)}
            autoComplete="current-password"
          />
        </label>
        {error && (
          <p role="alert" className="text-danger">
            {error}
          </p>
        )}
        <button
          type="submit"
          disabled={loading || !login || !password}
          className="rounded-xl border-[1.5px] border-ink bg-primary p-3 font-semibold text-ink disabled:opacity-50"
        >
          {loading ? 'Entrando...' : 'Entrar'}
        </button>
      </form>
    </main>
  )
}
