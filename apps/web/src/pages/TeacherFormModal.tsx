import { stackedField } from '@/lib/utils'
import { useState, type FormEvent } from 'react'
import { ApiError } from '../api/apiClient'
import { DeleteButton } from '../components/DeleteButton'
import { Modal } from '../components/Modal'
import { Button } from '../components/ui/button'
import { Input } from '../components/ui/input'
import { Label } from '../components/ui/label'
import { Switch } from '../components/ui/switch'
import { formatPhone } from '../lib/formatters'
import { loginEmail } from '../lib/phone'
import { parseMoneyInput } from '../lib/enrollmentForm'
import type { InstrumentOption } from '../lib/enrollmentForm'
import type { SaveTeacher, Teacher } from './teachersGateway'

interface TeacherFormModalProps {
  teacher: Teacher | null
  instruments: InstrumentOption[]
  onSubmit: (teacher: SaveTeacher) => Promise<string | null>
  onInvite: (teacher: Teacher, email: string) => Promise<string | null>
  onDelete?: (teacher: Teacher) => Promise<string | null>
  onClose: () => void
  limited?: boolean
}

function orNull(text: string): string | null {
  const trimmed = text.trim()
  return trimmed === '' ? null : trimmed
}

export function TeacherFormModal({ teacher, instruments, onSubmit, onInvite, onDelete, onClose, limited = false }: TeacherFormModalProps) {
  const [name, setName] = useState(teacher?.name ?? '')
  const [phone, setPhone] = useState(formatPhone(teacher?.phone ?? ''))
  const [pixKey, setPixKey] = useState(teacher?.pixKey ?? '')
  const [percentage, setPercentage] = useState(String(teacher?.payoutPercentage ?? 50))
  const [instrumentIds, setInstrumentIds] = useState<number[]>(teacher?.instruments.map((item) => item.id) ?? [])
  const [active, setActive] = useState(teacher?.active ?? true)
  const [error, setError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)
  const [code, setCode] = useState<string | null>(null)

  function toggle(id: number) {
    setInstrumentIds((current) => (current.includes(id) ? current.filter((item) => item !== id) : [...current, id]))
  }

  async function submit(event: FormEvent) {
    event.preventDefault()
    if (name.trim() === '') {
      setError('Informe o nome do professor.')
      return
    }
    const value = parseMoneyInput(percentage)
    if (!limited && (value === null || value < 0 || value > 100)) {
      setError('O percentual do repasse vai de 0 a 100.')
      return
    }
    setSaving(true)
    const failure = await onSubmit({
      name: name.trim(),
      phone: orNull(phone),
      pixKey: limited ? null : orNull(pixKey),
      payoutPercentage: limited ? 0 : (value ?? 0),
      active,
      instrumentIds,
    })
    setSaving(false)
    if (failure) setError(failure)
  }

  async function generateCode() {
    if (!teacher) return
    const email = loginEmail(phone)
    if (!email) {
      setError('Informe um celular válido com DDD para gerar o código.')
      return
    }
    setError(null)
    try {
      const response = await onInvite(teacher, email)
      setCode(response)
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : 'Não foi possível gerar o código.')
    }
  }

  return (
    <Modal title={teacher ? 'Editar professor' : 'Novo professor'} onClose={onClose}>
      <form onSubmit={submit} className="flex flex-col gap-4">
        <Label className={stackedField}>
          Nome *
          <Input value={name} onChange={(event) => setName(event.target.value)} />
        </Label>
        <Label className={stackedField}>
          Celular / WhatsApp
          <Input
            inputMode="tel"
            value={phone}
            placeholder="(85) 90000-0000"
            onChange={(event) => setPhone(formatPhone(event.target.value))}
          />
          {!limited && <span className="text-[13px] text-muted-foreground">Já entra no app com este celular</span>}
        </Label>
        {teacher && !limited && (
          <div className="flex flex-col gap-2">
            <Button type="button" variant="secondary" className="self-start" onClick={() => void generateCode()}>
              Gerar código para nova senha
            </Button>
            {code && (
              <p role="status" className="m-0 rounded-xl border border-line shadow-card bg-surface p-3">
                Código de acesso: <b>{code}</b>
                <span className="block text-[13px] text-muted-foreground">Envie pelo WhatsApp. Ele vale uma vez só.</span>
              </p>
            )}
          </div>
        )}
        {!limited && (
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
            <Label className={stackedField}>
              Chave Pix
              <Input value={pixKey} onChange={(event) => setPixKey(event.target.value)} />
            </Label>
            <Label className={stackedField}>
              Repasse (%)
              <Input inputMode="decimal" value={percentage} onChange={(event) => setPercentage(event.target.value)} />
            </Label>
          </div>
        )}
        <fieldset className="m-0 flex flex-col gap-2 border-0 p-0">
          <legend className="mb-2 p-0 text-sm font-medium">Instrumentos</legend>
          <div className="flex flex-wrap gap-2">
            {instruments.map((instrument) => (
              <Button
                key={instrument.id}
                type="button"
                variant="secondary"
                aria-pressed={instrumentIds.includes(instrument.id)}
                className="rounded-full px-4 font-medium aria-pressed:bg-primary"
                onClick={() => toggle(instrument.id)}
              >
                {instrument.name}
              </Button>
            ))}
          </div>
        </fieldset>
        <Label className="flex-row items-center justify-between gap-3 font-normal leading-normal">
          <span>
            Professor ativo
            <span className="block text-[13px] text-muted-foreground">Desative quando o professor sair da escola</span>
          </span>
          <Switch checked={active} onCheckedChange={setActive} />
        </Label>
        {error && (
          <p role="alert" className="text-danger">
            {error}
          </p>
        )}
        <div className="flex items-center justify-between gap-3">
          {teacher && onDelete ? <DeleteButton title="Excluir professor" subtitle={teacher.name} onDelete={() => onDelete(teacher)} /> : <span />}
          <div className="flex gap-3">
            <Button type="button" variant="ghost" onClick={onClose}>
              Cancelar
            </Button>
            <Button type="submit" disabled={saving}>
              Salvar
            </Button>
          </div>
        </div>
      </form>
    </Modal>
  )
}
