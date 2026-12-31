import { stackedField } from '@/lib/utils'
import { useState, type FormEvent } from 'react'
import { emailProblem, phoneProblem } from '../lib/contactForm'
import { formatPhone } from '../lib/formatters'
import { Modal } from './Modal'
import { PasswordInput } from './PasswordInput'
import { Button } from './ui/button'
import { Input } from './ui/input'
import { Label } from './ui/label'

export type ContactKind = 'phone' | 'email'

interface ContactModalProps {
  kind: ContactKind
  isLogin: boolean
  current: string | null
  onSave: (value: string, currentPassword: string) => Promise<string | null>
  onClose: () => void
}

const TITLES: Record<ContactKind, string> = { phone: 'Mudar celular', email: 'E-mail' }

export function ContactModal({ kind, isLogin, current, onSave, onClose }: ContactModalProps) {
  const [value, setValue] = useState(kind === 'phone' ? formatPhone(current ?? '') : (current ?? ''))
  const [password, setPassword] = useState('')
  const [error, setError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)
  const [sentTo, setSentTo] = useState<string | null>(null)

  async function submit(event: FormEvent) {
    event.preventDefault()
    const problem = kind === 'phone' ? phoneProblem(value) : emailProblem(value)
    if (problem) {
      setError(problem)
      return
    }
    if (password === '') {
      setError('Digite a sua senha atual.')
      return
    }
    setSaving(true)
    setError(null)
    const failure = await onSave(value.trim(), password)
    setSaving(false)
    if (failure) {
      setError(failure)
      return
    }
    if (kind === 'phone') onClose()
    else setSentTo(value.trim().toLowerCase())
  }

  if (sentTo) {
    return (
      <Modal title="Confira o seu e-mail" onClose={onClose}>
        <div className="flex flex-col gap-4">
          <p role="status" className="m-0 rounded-xl border-[1.5px] border-ink bg-success-soft p-3 text-[14px] leading-snug">
            Enviamos um link para {sentTo}. Toque nele para confirmar.
            {isLogin && ' O seu login só muda depois dessa confirmação.'}
          </p>
          <div className="form-actions flex justify-end gap-3">
            <Button type="button" onClick={onClose}>
              Fechar
            </Button>
          </div>
        </div>
      </Modal>
    )
  }

  return (
    <Modal title={TITLES[kind]} onClose={onClose}>
      <form onSubmit={(event) => void submit(event)} className="flex flex-col gap-4">
        <Label className={stackedField}>
          {kind === 'phone' ? 'Novo celular com DDD *' : 'E-mail *'}
          <Input
            value={value}
            inputMode={kind === 'phone' ? 'tel' : 'email'}
            autoComplete={kind === 'phone' ? 'tel' : 'email'}
            onChange={(event) => setValue(kind === 'phone' ? formatPhone(event.target.value) : event.target.value)}
          />
          <span className="text-[13px] font-normal text-muted-foreground">
            {kind === 'phone'
              ? 'É com este número que você entra. Se ele já for de outra pessoa, não dá para usar.'
              : isLogin
                ? 'É com este e-mail que você entra. Mandamos um link para o endereço novo, e o login só muda depois que você tocar nele.'
                : 'Usamos este e-mail para mandar o link de nova senha. Mandamos um link para confirmar.'}
          </span>
        </Label>
        <Label className={stackedField}>
          Sua senha atual *
          <PasswordInput aria-label="Sua senha atual" value={password} onChange={(event) => setPassword(event.target.value)} autoComplete="current-password" />
        </Label>
        {error && (
          <p role="alert" className="text-danger">
            {error}
          </p>
        )}
        <div className="form-actions flex justify-end gap-3">
          <Button type="button" variant="ghost" onClick={onClose}>
            Cancelar
          </Button>
          <Button type="submit" disabled={saving}>
            {saving ? 'Salvando...' : kind === 'phone' ? 'Salvar' : 'Enviar link'}
          </Button>
        </div>
      </form>
    </Modal>
  )
}
