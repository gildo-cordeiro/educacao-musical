import { stackedField } from '@/lib/utils'
import { useState, type FormEvent } from 'react'
import { Link, Navigate } from 'react-router'
import { useAuth } from '../auth/AuthProvider'
import { AUTH_LINK, AuthCard } from '../components/AuthCard'
import { Button } from '../components/ui/button'
import { Input } from '../components/ui/input'
import { Label } from '../components/ui/label'
import { formatPhone } from '../lib/formatters'
import { isPhoneLoginEmail } from '../lib/passwordForm'
import { loginEmail } from '../lib/phone'

export function InvitePage() {
  const { session, acceptInvite } = useAuth()
  const [phone, setPhone] = useState('')
  const [code, setCode] = useState('')
  const [error, setError] = useState<string | null>(null)
  const [loading, setLoading] = useState(false)

  if (session) return <Navigate to="/inicio" replace />

  async function submit(event: FormEvent) {
    event.preventDefault()
    const email = loginEmail(phone)
    const digits = code.replace(/\D/g, '')
    if (!email || !isPhoneLoginEmail(email)) {
      setError('Informe o celular com DDD.')
      return
    }
    if (!/^\d{6,10}$/.test(digits)) {
      setError('Digite o código, só com números.')
      return
    }
    setLoading(true)
    setError(null)
    const failure = await acceptInvite(email, digits)
    if (failure) setError(failure)
    setLoading(false)
  }

  return (
    <AuthCard>
      <form onSubmit={submit} className="flex flex-col gap-4 p-6">
        <h2 className="m-0 font-display text-2xl font-medium">Recebi um convite</h2>
        <p className="m-0 text-[14px] leading-snug text-muted-foreground">Digite o seu celular e o código que a escola mandou para você.</p>
        <Label className={stackedField}>
          Celular com DDD
          <Input inputMode="tel" value={phone} onChange={(event) => setPhone(formatPhone(event.target.value))} autoComplete="tel" />
        </Label>
        <Label className={stackedField}>
          Código do convite
          <Input inputMode="numeric" value={code} onChange={(event) => setCode(event.target.value)} autoComplete="one-time-code" />
        </Label>
        {error && (
          <p role="alert" className="m-0 text-danger">
            {error}
          </p>
        )}
        <Button type="submit" disabled={loading || !phone || !code}>
          {loading ? 'Entrando...' : 'Entrar'}
        </Button>
        <Link to="/entrar" className={AUTH_LINK}>
          Voltar para entrar
        </Link>
      </form>
    </AuthCard>
  )
}
