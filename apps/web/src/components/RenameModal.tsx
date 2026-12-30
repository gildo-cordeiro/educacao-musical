import { stackedField } from '@/lib/utils'
import { useState, type FormEvent } from 'react'
import { MAX_NAME, nameProblem } from '../lib/personName'
import { Modal } from './Modal'
import { Button } from './ui/button'
import { Input } from './ui/input'
import { Label } from './ui/label'

interface RenameModalProps {
  current: string
  onSave: (name: string) => Promise<string | null>
  onClose: () => void
}

export function RenameModal({ current, onSave, onClose }: RenameModalProps) {
  const [name, setName] = useState(current)
  const [error, setError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)

  async function submit(event: FormEvent) {
    event.preventDefault()
    const problem = nameProblem(name)
    if (problem) {
      setError(problem)
      return
    }
    setSaving(true)
    const failure = await onSave(name.trim())
    setSaving(false)
    if (failure) setError(failure)
  }

  return (
    <Modal title="Mudar meu nome" onClose={onClose}>
      <form onSubmit={(event) => void submit(event)} className="flex flex-col gap-4">
        <Label className={stackedField}>
          Nome *
          <Input value={name} maxLength={MAX_NAME + 20} autoComplete="name" onChange={(event) => setName(event.target.value)} />
          <span className="text-[13px] font-normal text-muted-foreground">Até {MAX_NAME} letras. Aparece no menu e nas aulas.</span>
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
            Salvar
          </Button>
        </div>
      </form>
    </Modal>
  )
}
