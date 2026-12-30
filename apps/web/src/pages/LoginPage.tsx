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
    <main className="mx-auto flex min-h-dvh max-w-sm flex-col justify-center gap-6 p-6">
      <h1 className="m-0">
        <Logo size={56} />
        <span className="sr-only">{brand.name}</span>
      </h1>
      <form onSubmit={submit} className="flex flex-col gap-4">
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
    </main>
  )
}
