import { stackedField } from '@/lib/utils'
import { useState, type FormEvent } from 'react'
import { Link, Navigate } from 'react-router'
import { useAuth } from '../auth/AuthProvider'
import { AUTH_LINK, AuthCard } from '../components/AuthCard'
import { PasswordInput } from '../components/PasswordInput'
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

  if (session) return <Navigate to="/inicio" replace />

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
    <AuthCard>
      <form onSubmit={submit} className="flex flex-col gap-4 p-6">
        <Label className={stackedField}>
          E-mail ou telefone
          <Input value={login} onChange={(event) => setLogin(event.target.value)} autoComplete="username" />
        </Label>
        <Label className={stackedField}>
          Senha
          <PasswordInput aria-label="Senha" value={password} onChange={(event) => setPassword(event.target.value)} autoComplete="current-password" />
        </Label>
        {error && (
          <p role="alert" className="text-danger">
            {error}
          </p>
        )}
        <Button type="submit" disabled={loading || !login || !password}>
          {loading ? 'Entrando...' : 'Entrar'}
        </Button>
        <div className="flex justify-between">
          <Link to="/esqueci-a-senha" className={AUTH_LINK}>
            Esqueci a senha
          </Link>
          <Link to="/convite" className={AUTH_LINK}>
            Recebi um convite
          </Link>
        </div>
      </form>
    </AuthCard>
  )
}
