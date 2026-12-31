import { useState } from 'react'
import { Link, useSearchParams } from 'react-router'
import { useAuth } from '../auth/AuthProvider'
import { AUTH_LINK, AuthCard } from '../components/AuthCard'
import { Button } from '../components/ui/button'

export function ConfirmEmailPage() {
  const { confirmEmail } = useAuth()
  const token = useSearchParams()[0].get('token') ?? ''
  const [saving, setSaving] = useState(false)
  const [done, setDone] = useState(false)
  const [error, setError] = useState<string | null>(null)

  async function confirm() {
    setSaving(true)
    setError(null)
    const failure = await confirmEmail(token)
    setSaving(false)
    if (failure) setError(failure)
    else setDone(true)
  }

  return (
    <AuthCard>
      <div className="flex flex-col gap-4 p-6">
        <h2 className="m-0 font-display text-2xl font-medium">{done ? 'E-mail confirmado' : 'Confirmar e-mail'}</h2>
        {done ? (
          <>
            <p role="status" className="m-0 rounded-xl border-[1.5px] border-ink bg-success-soft p-3 text-[14px] leading-snug">
              Pronto! Este e-mail já vale na sua conta.
            </p>
            <Button asChild>
              <Link to="/entrar">Entrar</Link>
            </Button>
          </>
        ) : !token ? (
          <p role="alert" className="m-0 text-danger">
            Este link está incompleto. Peça um novo em "Meu perfil".
          </p>
        ) : (
          <>
            <p className="m-0 text-[14px] leading-snug text-muted-foreground">Toque no botão para usar este e-mail na sua conta.</p>
            {error && (
              <p role="alert" className="m-0 text-danger">
                {error}
              </p>
            )}
            <Button type="button" disabled={saving} onClick={() => void confirm()}>
              {saving ? 'Confirmando...' : 'Confirmar e-mail'}
            </Button>
          </>
        )}
        <Link to="/entrar" className={AUTH_LINK}>
          Ir para o início
        </Link>
      </div>
    </AuthCard>
  )
}
