import { useState, type FormEvent } from 'react'
import { Modal } from '../components/Modal'
import { formatCpf, formatPhone } from '../lib/formatters'
import type { SaveStudent, Student } from './studentsGateway'

interface StudentFormModalProps {
  student: Student | null
  onSubmit: (student: SaveStudent) => Promise<string | null>
  onClose: () => void
}

const FIELD = 'min-h-11 rounded-xl border-[1.5px] border-ink bg-surface px-3 text-[15px]'

function orNull(text: string): string | null {
  const trimmed = text.trim()
  return trimmed === '' ? null : trimmed
}

export function StudentFormModal({ student, onSubmit, onClose }: StudentFormModalProps) {
  const [name, setName] = useState(student?.name ?? '')
  const [birthDate, setBirthDate] = useState(student?.birthDate ?? '')
  const [phone, setPhone] = useState(formatPhone(student?.phone ?? ''))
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
    const hasGuardian = [guardianName, guardianPhone, guardianCpf].some((value) => value.trim() !== '')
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
        ? { name: guardianName.trim(), phone: orNull(guardianPhone), cpf: orNull(guardianCpf) }
        : null,
    })
    setSaving(false)
    if (failure) setError(failure)
  }

  return (
    <Modal title={student ? 'Editar aluno' : 'Novo aluno'} onClose={onClose}>
      <form onSubmit={submit} className="form-actions-host flex flex-col gap-4">
        <label className="flex flex-col gap-1">
          Nome completo *
          <input className={FIELD} value={name} onChange={(event) => setName(event.target.value)} />
        </label>
        <label className="flex flex-col gap-1">
          Data de nascimento
          <input type="date" className={FIELD} value={birthDate} onChange={(event) => setBirthDate(event.target.value)} />
        </label>
        <label className="flex flex-col gap-1">
          Telefone / WhatsApp
          <input
            inputMode="tel"
            className={FIELD}
            value={phone}
            placeholder="(85) 90000-0000"
            onChange={(event) => setPhone(formatPhone(event.target.value))}
          />
        </label>
        <label className="flex flex-col gap-1">
          Instagram
          <input className={FIELD} value={instagram} placeholder="@usuario" onChange={(event) => setInstagram(event.target.value)} />
        </label>
        <label className="flex flex-col gap-1">
          Necessidades específicas
          <textarea
            className="min-h-20 rounded-xl border-[1.5px] border-ink bg-surface p-3 text-[15px]"
            value={specialNeeds}
            onChange={(event) => setSpecialNeeds(event.target.value)}
          />
          <span className="text-[13px] text-muted-foreground">Visível só para o administrador e o professor do aluno</span>
        </label>
        <fieldset className="flex flex-col gap-3 rounded-xl border-[1.5px] border-ink p-3">
          <legend className="px-1 text-sm font-semibold">Responsável (obrigatório para menor de idade)</legend>
          <label className="flex flex-col gap-1">
            Nome do responsável
            <input className={FIELD} value={guardianName} onChange={(event) => setGuardianName(event.target.value)} />
          </label>
          <label className="flex flex-col gap-1">
            Telefone do responsável
            <input
              inputMode="tel"
              className={FIELD}
              value={guardianPhone}
              placeholder="(85) 90000-0000"
              onChange={(event) => setGuardianPhone(formatPhone(event.target.value))}
            />
          </label>
          <label className="flex flex-col gap-1">
            CPF do responsável
            <input
              inputMode="numeric"
              className={FIELD}
              value={guardianCpf}
              placeholder="000.000.000-00"
              onChange={(event) => setGuardianCpf(formatCpf(event.target.value))}
            />
          </label>
        </fieldset>
        <label className="flex items-center justify-between gap-3">
          <span>
            Aluno ativo
            <span className="block text-[13px] text-muted-foreground">Desative quando o aluno sair da escola</span>
          </span>
          <input type="checkbox" className="size-6 accent-ink" checked={active} onChange={(event) => setActive(event.target.checked)} />
        </label>
        {error && (
          <p role="alert" className="text-danger">
            {error}
          </p>
        )}
        <div className="form-actions flex justify-end gap-3">
          <button type="button" className="min-h-11 px-4 underline" onClick={onClose}>
            Cancelar
          </button>
          <button
            type="submit"
            disabled={saving}
            className="min-h-11 rounded-xl border-[1.5px] border-ink bg-primary px-5 font-semibold disabled:opacity-50"
          >
            Salvar
          </button>
        </div>
      </form>
    </Modal>
  )
}
