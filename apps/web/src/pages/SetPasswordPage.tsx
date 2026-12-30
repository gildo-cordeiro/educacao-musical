import { stackedField } from '@/lib/utils'
import { useState, type FormEvent } from 'react'
import { useAuth } from '../auth/AuthProvider'
import { AUTH_LINK, AuthCard } from '../components/AuthCard'
import { PasswordInput } from '../components/PasswordInput'
import { Button } from '../components/ui/button'
import { Label } from '../components/ui/label'
import { passwordProblem } from '../lib/passwordForm'

export function SetPasswordPage() {
  const { savePassword, signOut } = useAuth()
  const [password, setPassword] = useState('')
  const [confirmation, setConfirmation] = useState('')
  const [error, setError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)

  async function submit(event: FormEvent) {
    event.preventDefault()
    const problem = passwordProblem(password, confirmation)
    if (problem) {
      setError(problem)
      return
    }
    setSaving(true)
    setError(await savePassword(password))
    setSaving(false)
  }

  return (
    <AuthCard>
      <form onSubmit={submit} className="flex flex-col gap-4 p-6">
        <h2 className="m-0 font-display text-2xl font-medium">Criar senha</h2>
        <p className="m-0 text-[14px] leading-snug text-muted-foreground">Crie a senha que você vai usar para entrar no site e no app.</p>
        <Label className={stackedField}>
          Senha
          <PasswordInput aria-label="Senha" value={password} onChange={(event) => setPassword(event.target.value)} autoComplete="new-password" />
        </Label>
        <Label className={stackedField}>
          Repita a senha
          <PasswordInput aria-label="Repita a senha" value={confirmation} onChange={(event) => setConfirmation(event.target.value)} autoComplete="new-password" />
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
        <button type="button" onClick={() => void signOut()} className={AUTH_LINK}>
          Sair
        </button>
      </form>
    </AuthCard>
  )
}
