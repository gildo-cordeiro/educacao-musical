import { stackedField } from '@/lib/utils'
import { useState, type FormEvent } from 'react'
import { Modal } from '../components/Modal'
import { formatCpf, formatPhone } from '../lib/formatters'
import type { SaveStudent, Student } from './studentsGateway'
import { Button } from '../components/ui/button'
import { Input } from '../components/ui/input'
import { Label } from '../components/ui/label'
import { Switch } from '../components/ui/switch'
import { Textarea } from '../components/ui/textarea'

interface StudentFormModalProps {
  student: Student | null
  initial?: { name: string; phone: string | null }
  withCpf?: boolean
  onSubmit: (student: SaveStudent) => Promise<string | null>
  onClose: () => void
}

function orNull(text: string): string | null {
  const trimmed = text.trim()
  return trimmed === '' ? null : trimmed
}

export function StudentFormModal({ student, initial, withCpf = true, onSubmit, onClose }: StudentFormModalProps) {
  const [name, setName] = useState(student?.name ?? initial?.name ?? '')
  const [birthDate, setBirthDate] = useState(student?.birthDate ?? '')
  const [phone, setPhone] = useState(formatPhone(student?.phone ?? initial?.phone ?? ''))
  const [instagram, setInstagram] = useState(student?.instagram ?? '')
  const [specialNeeds, setSpecialNeeds] = useState(student?.specialNeeds ?? '')
  const [guardianName, setGuardianName] = useState(student?.guardian?.name ?? '')
  const [guardianPhone, setGuardianPhone] = useState(formatPhone(student?.guardian?.phone ?? ''))
  const [guardianCpf, setGuardianCpf] = useState(formatCpf(student?.guardian?.cpf ?? ''))
  const [active, setActive] = useState(student?.active ?? true)
  const [error, setError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)

  async function submit(event: FormEvent) {
    event.preventDefault()
    if (name.trim() === '') {
      setError('Informe o nome do aluno.')
      return
    }
    const hasGuardian = [guardianName, guardianPhone, withCpf ? guardianCpf : ''].some((value) => value.trim() !== '')
    if (hasGuardian && guardianName.trim() === '') {
      setError('Informe o nome do responsável.')
      return
    }
    setSaving(true)
    const failure = await onSubmit({
      name: name.trim(),
      birthDate: orNull(birthDate),
      phone: orNull(phone),
      instagram: orNull(instagram),
      specialNeeds: orNull(specialNeeds),
      active,
      guardian: hasGuardian
        ? { name: guardianName.trim(), phone: orNull(guardianPhone), cpf: withCpf ? orNull(guardianCpf) : null }
        : null,
    })
    setSaving(false)
    if (failure) setError(failure)
  }

  return (
    <Modal title={student ? 'Editar aluno' : 'Novo aluno'} onClose={onClose}>
      <form onSubmit={submit} className="form-actions-host flex flex-col gap-4">
        <Label className={stackedField}>
          Nome completo *
          <Input value={name} onChange={(event) => setName(event.target.value)} />
        </Label>
        <Label className={stackedField}>
          Data de nascimento
          <Input type="date" value={birthDate} onChange={(event) => setBirthDate(event.target.value)} />
        </Label>
        <Label className={stackedField}>
          Telefone / WhatsApp
          <Input
            inputMode="tel"
            value={phone}
            placeholder="(85) 90000-0000"
            onChange={(event) => setPhone(formatPhone(event.target.value))}
          />
        </Label>
        <Label className={stackedField}>
          Instagram
          <Input value={instagram} placeholder="@usuario" onChange={(event) => setInstagram(event.target.value)} />
        </Label>
        <Label className={stackedField}>
          Necessidades específicas
          <Textarea
            value={specialNeeds}
            onChange={(event) => setSpecialNeeds(event.target.value)}
          />
          <span className="text-[13px] text-muted-foreground">Visível só para o administrador e o professor do aluno</span>
        </Label>
        <fieldset className="flex flex-col gap-3 rounded-xl border border-line shadow-card p-3">
          <legend className="px-1 text-sm font-semibold">Responsável (obrigatório para menor de idade)</legend>
          <Label className={stackedField}>
            Nome do responsável
            <Input value={guardianName} onChange={(event) => setGuardianName(event.target.value)} />
          </Label>
          <Label className={stackedField}>
            Telefone do responsável
            <Input
              inputMode="tel"
              value={guardianPhone}
              placeholder="(85) 90000-0000"
              onChange={(event) => setGuardianPhone(formatPhone(event.target.value))}
            />
          </Label>
          {withCpf && (
            <Label className={stackedField}>
              CPF do responsável
              <Input
                inputMode="numeric"
                value={guardianCpf}
                placeholder="000.000.000-00"
                onChange={(event) => setGuardianCpf(formatCpf(event.target.value))}
              />
            </Label>
          )}
        </fieldset>
        <Label className="flex-row items-center justify-between gap-3 font-normal leading-normal">
          <span>
            Aluno ativo
            <span className="block text-[13px] text-muted-foreground">Desative quando o aluno sair da escola</span>
          </span>
          <Switch checked={active} onCheckedChange={setActive} />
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
