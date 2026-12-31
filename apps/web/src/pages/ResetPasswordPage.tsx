import { stackedField } from '@/lib/utils'
import { useState, type FormEvent } from 'react'
import { Link, useSearchParams } from 'react-router'
import { useAuth } from '../auth/AuthProvider'
import { AUTH_LINK, AuthCard } from '../components/AuthCard'
import { PasswordInput } from '../components/PasswordInput'
import { Button } from '../components/ui/button'
import { Label } from '../components/ui/label'
import { passwordProblem } from '../lib/passwordForm'

const NOTE = 'm-0 rounded-xl border-[1.5px] border-ink bg-primary/25 p-3 text-[13.5px] leading-snug'

export function ResetPasswordPage() {
  const { confirmPasswordReset } = useAuth()
  const token = useSearchParams()[0].get('token') ?? ''
  const [password, setPassword] = useState('')
  const [confirmation, setConfirmation] = useState('')
  const [error, setError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)
  const [done, setDone] = useState(false)

  async function submit(event: FormEvent) {
    event.preventDefault()
    const problem = passwordProblem(password, confirmation)
    if (problem) {
      setError(problem)
      return
    }
    setError(null)
    setSaving(true)
    const failure = await confirmPasswordReset(token, password)
    setSaving(false)
    if (failure) setError(failure)
    else setDone(true)
  }

  if (done) {
    return (
      <AuthCard>
        <div className="flex flex-col gap-4 p-6">
          <h2 className="m-0 font-display text-2xl font-medium">Senha alterada</h2>
          <p role="status" className="m-0 rounded-xl border-[1.5px] border-ink bg-success-soft p-3 text-[14px] leading-snug">
            Pronto! Agora é só entrar com a nova senha, no site ou no app.
          </p>
          <Button asChild>
            <Link to="/entrar">Entrar</Link>
          </Button>
        </div>
      </AuthCard>
    )
  }

  if (!token) {
    return (
      <AuthCard>
        <div className="flex flex-col gap-4 p-6">
          <h2 className="m-0 font-display text-2xl font-medium">Link incompleto</h2>
          <p role="alert" className={NOTE}>
            Este link está incompleto. Peça um novo em "Esqueci a senha".
          </p>
          <Link to="/esqueci-a-senha" className={AUTH_LINK}>
            Pedir um novo link
          </Link>
        </div>
      </AuthCard>
    )
  }

  return (
    <AuthCard>
      <form onSubmit={(event) => void submit(event)} className="flex flex-col gap-4 p-6">
        <h2 className="m-0 font-display text-2xl font-medium">Criar nova senha</h2>
        <p className="m-0 text-[14px] leading-snug text-muted-foreground">Escolha uma senha que você ainda não usou.</p>
        <Label className={stackedField}>
          Nova senha
          <PasswordInput aria-label="Nova senha" value={password} onChange={(event) => setPassword(event.target.value)} autoComplete="new-password" />
        </Label>
        <Label className={stackedField}>
          Repetir a senha
          <PasswordInput aria-label="Repetir a senha" value={confirmation} onChange={(event) => setConfirmation(event.target.value)} autoComplete="new-password" />
        </Label>
        <p className="m-0 text-[13px] text-muted-foreground">Use pelo menos 6 caracteres.</p>
        {error && (
          <p role="alert" className="m-0 text-danger">
            {error}
          </p>
        )}
        <Button type="submit" disabled={saving || !password || !confirmation}>
          {saving ? 'Salvando...' : 'Salvar senha'}
        </Button>
        <p className={NOTE}>Link vencido ou já usado? Peça um novo em "Esqueci a senha".</p>
        <Link to="/esqueci-a-senha" className={AUTH_LINK}>
          Pedir um novo link
        </Link>
      </form>
    </AuthCard>
  )
}
