import { stackedField } from '@/lib/utils'
import { useState, type FormEvent } from 'react'
import { Modal } from '../components/Modal'
import { Button } from '../components/ui/button'
import { Input } from '../components/ui/input'
import { Label } from '../components/ui/label'
import { longDate, type Holiday } from '../lib/lessons'

interface HolidayModalProps {
  date: string
  holiday: Holiday | undefined
  onSave: (name: string | null) => Promise<string | null>
  onRemove: () => Promise<string | null>
  onClose: () => void
}

export function HolidayModal({ date, holiday, onSave, onRemove, onClose }: HolidayModalProps) {
  const [name, setName] = useState(holiday?.name ?? '')
  const [error, setError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)

  async function run(action: () => Promise<string | null>) {
    setSaving(true)
    const failure = await action()
    setSaving(false)
    if (failure) setError(failure)
  }

  function submit(event: FormEvent) {
    event.preventDefault()
    void run(() => onSave(name.trim() === '' ? null : name.trim()))
  }

  return (
    <Modal title={holiday ? 'Feriado' : 'Marcar feriado'} subtitle={longDate(date)} onClose={onClose}>
      <form onSubmit={submit} className="flex flex-col gap-4">
        <p className="m-0 text-[13px] text-muted-foreground">Neste dia não há presença para marcar nem reposição.</p>
        <Label className={stackedField}>
          Nome do feriado (opcional)
          <Input value={name} onChange={(event) => setName(event.target.value)} />
        </Label>
        {error && (
          <p role="alert" className="text-danger">
            {error}
          </p>
        )}
        <div className="flex flex-wrap justify-between gap-3">
          {holiday ? (
            <Button type="button" variant="secondary" disabled={saving} onClick={() => void run(onRemove)}>
              Desmarcar feriado
            </Button>
          ) : (
            <span />
          )}
          <div className="flex gap-3">
            <Button type="button" variant="ghost" onClick={onClose}>
              Cancelar
            </Button>
            <Button type="submit" disabled={saving}>
              {holiday ? 'Salvar' : 'Marcar feriado'}
            </Button>
          </div>
        </div>
      </form>
    </Modal>
  )
}
