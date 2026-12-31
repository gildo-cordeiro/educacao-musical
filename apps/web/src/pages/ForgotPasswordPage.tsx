import { stackedField } from '@/lib/utils'
import { useState, type FormEvent } from 'react'
import { Link } from 'react-router'
import { useAuth } from '../auth/AuthProvider'
import { AUTH_LINK, AuthCard } from '../components/AuthCard'
import { Button } from '../components/ui/button'
import { Input } from '../components/ui/input'
import { Label } from '../components/ui/label'
import { loginEmail } from '../lib/phone'

const NOTE = 'm-0 rounded-xl border-[1.5px] border-ink bg-primary/25 p-3 text-[13.5px] leading-snug'

export function ForgotPasswordPage() {
  const { requestPasswordReset } = useAuth()
  const [login, setLogin] = useState('')
  const [sent, setSent] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [loading, setLoading] = useState(false)

  async function submit(event: FormEvent) {
    event.preventDefault()
    if (!loginEmail(login)) {
      setError('Informe um e-mail ou um celular com DDD.')
      return
    }
    setLoading(true)
    setError(null)
    const failure = await requestPasswordReset(login.trim())
    if (failure) setError(failure)
    else setSent(true)
    setLoading(false)
  }

  if (sent) {
    return (
      <AuthCard>
        <div className="flex flex-col gap-4 p-6">
          <h2 className="m-0 font-display text-2xl font-medium">Confira o seu e-mail</h2>
          <p role="status" className="m-0 rounded-xl border-[1.5px] border-ink bg-success-soft p-3 text-[14px] leading-snug">
            Se este login tiver um e-mail cadastrado, o link para criar uma nova senha já está a caminho. Ele vale 1 hora e só funciona uma vez. Veja também o spam.
          </p>
          <Button type="button" variant="secondary" onClick={() => setSent(false)}>
            Enviar de novo
          </Button>
          <Link to="/entrar" className={AUTH_LINK}>
            Voltar para entrar
          </Link>
          <p className="m-0 text-center text-[13px] text-muted-foreground">Dá para pedir de novo depois de 1 minuto.</p>
        </div>
      </AuthCard>
    )
  }

  return (
    <AuthCard>
      <form onSubmit={(event) => void submit(event)} className="flex flex-col gap-4 p-6">
        <h2 className="m-0 font-display text-2xl font-medium">Esqueci a senha</h2>
        <p className="m-0 text-[14px] leading-snug text-muted-foreground">
          Digite o e-mail ou o celular do seu login. Vamos mandar um link para você criar uma nova senha.
        </p>
        <Label className={stackedField}>
          E-mail ou celular
          <Input value={login} onChange={(event) => setLogin(event.target.value)} autoComplete="username" />
        </Label>
        {error && (
          <p role="alert" className="m-0 text-danger">
            {error}
          </p>
        )}
        <Button type="submit" disabled={loading || !login}>
          {loading ? 'Enviando...' : 'Enviar link'}
        </Button>
        <p className={NOTE}>
          Sem e-mail cadastrado? Peça ao administrador da escola um código para nova senha (em Professores) e use "Recebi um convite".
        </p>
        <Link to="/entrar" className={AUTH_LINK}>
          Voltar para entrar
        </Link>
      </form>
    </AuthCard>
  )
}
