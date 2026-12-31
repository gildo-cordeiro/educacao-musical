import { stackedField } from '@/lib/utils'
import { useState, type FormEvent } from 'react'
import { DeleteButton } from '../components/DeleteButton'
import { Modal } from '../components/Modal'
import { Button } from '../components/ui/button'
import { Input } from '../components/ui/input'
import { Label } from '../components/ui/label'
import { NativeSelect } from '../components/ui/native-select'
import { formatPhone } from '../lib/formatters'
import { LEAD_LABELS, toTrialIso, trialDate, trialTime, type Lead, type LeadStatus } from '../lib/leads'
import type { SaveLead } from './leadsGateway'

interface LeadFormModalProps {
  lead: Lead | null
  instruments: { id: number; name: string }[]
  teachers: { id: number; name: string }[] | null
  canSetResult?: boolean
  onSubmit: (lead: SaveLead) => Promise<string | null>
  onDelete?: (lead: Lead) => Promise<string | null>
  onClose: () => void
}

const EDITABLE: Exclude<LeadStatus, 'enrolled'>[] = ['scheduled', 'attended', 'dropped']

export function LeadFormModal({ lead, instruments, teachers, canSetResult = true, onSubmit, onDelete, onClose }: LeadFormModalProps) {
  const [name, setName] = useState(lead?.name ?? '')
  const [phone, setPhone] = useState(formatPhone(lead?.phone ?? ''))
  const [instrumentId, setInstrumentId] = useState(lead?.instrumentId ? String(lead.instrumentId) : '')
  const [teacherId, setTeacherId] = useState(lead?.teacherId ? String(lead.teacherId) : '')
  const [date, setDate] = useState(lead?.trialClassAt ? trialDate(lead.trialClassAt) : '')
  const [time, setTime] = useState(lead?.trialClassAt ? trialTime(lead.trialClassAt) : '14:00')
  const [status, setStatus] = useState<Exclude<LeadStatus, 'enrolled'>>(lead && lead.status !== 'enrolled' ? lead.status : 'scheduled')
  const [error, setError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)

  async function submit(event: FormEvent) {
    event.preventDefault()
    if (name.trim() === '') {
      setError('Informe o nome do interessado.')
      return
    }
    if (date === '' || time === '') {
      setError('Informe o dia e a hora da aula experimental.')
      return
    }
    setSaving(true)
    const digits = phone.replace(/\D/g, '')
    const failure = await onSubmit({
      name: name.trim(),
      phone: digits === '' ? null : digits,
      instrumentId: instrumentId === '' ? null : Number(instrumentId),
      teacherId: teacherId === '' ? null : Number(teacherId),
      trialClassAt: toTrialIso(date, time),
      status: lead && lead.status !== 'enrolled' && canSetResult ? status : null,
    })
    setSaving(false)
    if (failure) setError(failure)
  }

  return (
    <Modal title={lead ? 'Editar interessado' : 'Novo interessado'} onClose={onClose}>
      <form onSubmit={submit} className="flex flex-col gap-4">
        <Label className={stackedField}>
          Nome *
          <Input value={name} onChange={(event) => setName(event.target.value)} />
        </Label>
        <Label className={stackedField}>
          Telefone / WhatsApp
          <Input inputMode="tel" value={phone} placeholder="(85) 90000-0000" onChange={(event) => setPhone(formatPhone(event.target.value))} />
        </Label>
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
          <Label className={stackedField}>
            Instrumento
            <NativeSelect value={instrumentId} onChange={(event) => setInstrumentId(event.target.value)}>
              <option value="">Não definido</option>
              {instruments.map((item) => (
                <option key={item.id} value={item.id}>
                  {item.name}
                </option>
              ))}
            </NativeSelect>
          </Label>
          {teachers && (
            <Label className={stackedField}>
              Professor
              <NativeSelect value={teacherId} onChange={(event) => setTeacherId(event.target.value)}>
                <option value="">Não definido</option>
                {teachers.map((item) => (
                  <option key={item.id} value={item.id}>
                    {item.name}
                  </option>
                ))}
              </NativeSelect>
            </Label>
          )}
        </div>
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
          <Label className={stackedField}>
            Dia da aula experimental *
            <Input type="date" value={date} onChange={(event) => setDate(event.target.value)} />
          </Label>
          <Label className={stackedField}>
            Hora *
            <Input type="time" value={time} onChange={(event) => setTime(event.target.value)} />
          </Label>
        </div>
        {lead && lead.status !== 'enrolled' && canSetResult && (
          <Label className={stackedField}>
            Resultado
            <NativeSelect value={status} onChange={(event) => setStatus(event.target.value as Exclude<LeadStatus, 'enrolled'>)}>
              {EDITABLE.map((item) => (
                <option key={item} value={item}>
                  {LEAD_LABELS[item]}
                </option>
              ))}
            </NativeSelect>
          </Label>
        )}
        {error && (
          <p role="alert" className="text-danger">
            {error}
          </p>
        )}
        <div className="flex items-center justify-between gap-3">
          {lead && onDelete ? <DeleteButton title="Excluir interessado" subtitle={lead.name} onDelete={() => onDelete(lead)} /> : <span />}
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
