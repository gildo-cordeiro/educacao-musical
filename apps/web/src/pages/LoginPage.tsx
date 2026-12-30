import { brand } from '../brand'
import { stackedField } from '@/lib/utils'
import { useState, type FormEvent } from 'react'
import { Navigate } from 'react-router'
import { useAuth } from '../auth/AuthProvider'
import { Logo } from '../components/Logo'
import { loginEmail } from '../lib/phone'
import { Button } from '../components/ui/button'
import { Input } from '../components/ui/input'
import { Label } from '../components/ui/label'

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
    <main className="flex min-h-dvh items-center justify-center bg-sidebar p-6">
      <div className="w-full max-w-sm overflow-hidden rounded-3xl bg-surface">
        <h1 className="m-0">
          <Logo className="block w-full" />
        </h1>
        <form onSubmit={submit} className="flex flex-col gap-4 p-6">
          <Label className={stackedField}>
            E-mail ou telefone
            <Input
              value={login}
              onChange={(event) => setLogin(event.target.value)}
              autoComplete="username"
            />
          </Label>
          <Label className={stackedField}>
            Senha
            <Input
              type="password"
              value={password}
              onChange={(event) => setPassword(event.target.value)}
              autoComplete="current-password"
            />
          </Label>
          {error && (
            <p role="alert" className="text-danger">
              {error}
            </p>
          )}
          <Button type="submit" disabled={loading || !login || !password}>
            {loading ? 'Entrando...' : 'Entrar'}
          </Button>
        </form>
      </div>
    </main>
  )
}
