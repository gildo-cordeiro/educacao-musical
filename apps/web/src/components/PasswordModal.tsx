import { stackedField } from '@/lib/utils'
import { useState, type FormEvent } from 'react'
import { passwordProblem } from '../lib/passwordForm'
import { Modal } from './Modal'
import { PasswordInput } from './PasswordInput'
import { Button } from './ui/button'
import { Label } from './ui/label'

interface PasswordModalProps {
  onSave: (current: string, next: string) => Promise<string | null>
  onClose: () => void
}

export function PasswordModal({ onSave, onClose }: PasswordModalProps) {
  const [current, setCurrent] = useState('')
  const [next, setNext] = useState('')
  const [confirmation, setConfirmation] = useState('')
  const [error, setError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)

  async function submit(event: FormEvent) {
    event.preventDefault()
    if (current === '') {
      setError('Digite a sua senha atual.')
      return
    }
    const problem = passwordProblem(next, confirmation)
    if (problem) {
      setError(problem)
      return
    }
    setSaving(true)
    setError(null)
    const failure = await onSave(current, next)
    setSaving(false)
    if (failure) setError(failure)
    else onClose()
  }

  return (
    <Modal title="Mudar senha" onClose={onClose}>
      <form onSubmit={(event) => void submit(event)} className="flex flex-col gap-4">
        <Label className={stackedField}>
          Senha atual *
          <PasswordInput aria-label="Senha atual" value={current} onChange={(event) => setCurrent(event.target.value)} autoComplete="current-password" />
        </Label>
        <Label className={stackedField}>
          Senha nova *
          <PasswordInput aria-label="Senha nova" value={next} onChange={(event) => setNext(event.target.value)} autoComplete="new-password" />
        </Label>
        <Label className={stackedField}>
          Repetir a senha nova *
          <PasswordInput aria-label="Repetir a senha nova" value={confirmation} onChange={(event) => setConfirmation(event.target.value)} autoComplete="new-password" />
          <span className="text-[13px] font-normal text-muted-foreground">Use pelo menos 6 caracteres.</span>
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
            {saving ? 'Salvando...' : 'Salvar senha'}
          </Button>
        </div>
      </form>
    </Modal>
  )
}
