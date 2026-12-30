import { stackedField } from '@/lib/utils'
import { useState, type FormEvent } from 'react'
import { Link } from 'react-router'
import { useAuth } from '../auth/AuthProvider'
import { AUTH_LINK, AuthCard } from '../components/AuthCard'
import { Button } from '../components/ui/button'
import { Input } from '../components/ui/input'
import { Label } from '../components/ui/label'
import { isPhoneLoginEmail } from '../lib/passwordForm'
import { loginEmail } from '../lib/phone'

export function ForgotPasswordPage() {
  const { requestPasswordReset } = useAuth()
  const [login, setLogin] = useState('')
  const [sentTo, setSentTo] = useState<string | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [loading, setLoading] = useState(false)

  async function submit(event: FormEvent) {
    event.preventDefault()
    const email = loginEmail(login)
    if (!email || isPhoneLoginEmail(email)) {
      setError('Informe o e-mail do seu login.')
      return
    }
    setLoading(true)
    setError(null)
    const failure = await requestPasswordReset(email)
    if (failure) setError(failure)
    else setSentTo(email)
    setLoading(false)
  }

  if (sentTo) {
    return (
      <AuthCard>
        <div className="flex flex-col gap-4 p-6">
          <h2 className="m-0 font-display text-2xl font-medium">Confira o seu e-mail</h2>
          <p role="status" className="m-0 rounded-xl border-[1.5px] border-ink bg-primary/25 p-3 text-[14px] leading-snug">
            Enviamos um link para <strong>{sentTo}</strong>. Toque nele para criar a nova senha. Pode levar alguns minutos; veja também o spam.
          </p>
          <Link to="/entrar" className={AUTH_LINK}>
            Voltar para entrar
          </Link>
        </div>
      </AuthCard>
    )
  }

  return (
    <AuthCard>
      <form onSubmit={submit} className="flex flex-col gap-4 p-6">
        <h2 className="m-0 font-display text-2xl font-medium">Esqueci a senha</h2>
        <p className="m-0 text-[14px] leading-snug text-muted-foreground">Enviaremos um link para o seu e-mail. Com ele você cria uma nova senha.</p>
        <Label className={stackedField}>
          E-mail do seu login
          <Input inputMode="email" value={login} onChange={(event) => setLogin(event.target.value)} autoComplete="email" />
        </Label>
        {error && (
          <p role="alert" className="m-0 text-danger">
            {error}
          </p>
        )}
        <Button type="submit" disabled={loading || !login}>
          {loading ? 'Enviando...' : 'Enviar link'}
        </Button>
        <p className="m-0 rounded-xl border-[1.5px] border-ink bg-primary/25 p-3 text-[13.5px] leading-snug">
          Entra com o celular? Peça ao administrador um código para nova senha (em Professores, no seu cadastro) e use "Recebi um convite".
        </p>
        <Link to="/entrar" className={AUTH_LINK}>
          Voltar para entrar
        </Link>
      </form>
    </AuthCard>
  )
}
