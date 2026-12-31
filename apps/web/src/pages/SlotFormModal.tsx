import { stackedField } from '@/lib/utils'
import { Info, Lock, Repeat } from 'lucide-react'
import { useState, type FormEvent } from 'react'
import { Modal } from '../components/Modal'
import { Button } from '../components/ui/button'
import { Input } from '../components/ui/input'
import { Label } from '../components/ui/label'
import { NativeSelect } from '../components/ui/native-select'
import { Switch } from '../components/ui/switch'
import { weekdayName } from '../lib/calendar'
import { dayMonth } from '../lib/lessons'
import { cn } from '../lib/utils'
import {
  durationLabel,
  durationOptions,
  emptySlotForm,
  slotFormError,
  slotFormFrom,
  slotRequest,
  MAX_GROUP_CAPACITY,
  type SlotFormState,
} from '../lib/slotForm'
import type { Room, TeacherOption } from './catalogGateway'
import type { SaveSlot, Slot } from './slotsGateway'

interface SlotFormModalProps {
  slot: Slot | null
  prefill?: { weekday: number; startTime: string }
  teachers: TeacherOption[]
  fixedTeacherId?: number
  rooms: Room[]
  today: string
  onSave: (request: SaveSlot) => Promise<string | null>
  onDelete: () => Promise<string | null>
  onClose: () => void
}

const WEEKDAY_ORDER = [1, 2, 3, 4, 5, 6, 0]

function capitalized(text: string): string {
  return text.charAt(0).toUpperCase() + text.slice(1)
}

export function SlotFormModal({ slot, prefill, teachers, fixedTeacherId, rooms, today, onSave, onDelete, onClose }: SlotFormModalProps) {
  const [form, setForm] = useState<SlotFormState>(() => {
    const initial = slot ? slotFormFrom(slot) : emptySlotForm(prefill)
    return fixedTeacherId === undefined ? initial : { ...initial, teacherId: String(fixedTeacherId) }
  })
  const [error, setError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)
  const [confirmingDelete, setConfirmingDelete] = useState(false)

  const taken = slot?.students.length ?? 0
  const hasStudents = taken > 0
  const choices = teachers.filter((teacher) => teacher.active || teacher.id === slot?.teacherId)
  const subtitle = slot
    ? `${capitalized(weekdayName(slot.weekday))} · ${slot.startTime.slice(0, 5)} · ${slot.roomName}`
    : 'Um horário que se repete toda semana.'

  function change(partial: Partial<SlotFormState>) {
    setForm((current) => ({ ...current, ...partial }))
  }

  function chooseKind(kind: SlotFormState['kind']) {
    change({ kind, capacity: kind === 'individual' ? '1' : form.capacity === '1' ? String(Math.max(2, taken)) : form.capacity })
  }

  async function run(action: () => Promise<string | null>) {
    setSaving(true)
    setError(null)
    const failure = await action()
    setSaving(false)
    if (failure) setError(failure)
  }

  function submit(event: FormEvent) {
    event.preventDefault()
    const problem = slotFormError(form, taken)
    if (problem) {
      setError(problem)
      return
    }
    void run(() => onSave(slotRequest(form)))
  }

  return (
    <Modal title={slot ? 'Editar horário' : 'Novo horário'} subtitle={subtitle} onClose={onClose} className="sm:max-w-lg">
      <form onSubmit={submit} noValidate className="flex flex-col gap-4">
        {!slot && (
          <p className="m-0 flex gap-2.5 rounded-xl bg-warning-soft p-3 text-[13px] leading-snug text-warning-ink">
            <Info size={18} className="mt-px shrink-0" aria-hidden="true" />
            <span>
              Cria um horário que <b>se repete toda semana</b>. Ele aparece tracejado no calendário e vira aula quando houver aluno matriculado.
            </span>
          </p>
        )}
        {slot && hasStudents && (
          <div className="flex gap-2.5 rounded-xl border border-line bg-background p-3 text-[13px]">
            <Lock size={18} className="mt-px shrink-0" aria-hidden="true" />
            <div>
              <b>Alunos neste horário</b>
              <p className="m-0 mt-1 flex flex-wrap gap-1.5">
                {slot.students.map((student) => (
                  <span key={student.enrollmentId} className="rounded-full border border-line bg-surface px-2.5 py-0.5">
                    {student.studentName}
                  </span>
                ))}
              </p>
            </div>
          </div>
        )}
        {slot && !hasStudents && (
          <p className="m-0 flex gap-2.5 rounded-xl bg-warning-soft p-3 text-[13px] leading-snug text-warning-ink">
            <Info size={18} className="mt-px shrink-0" aria-hidden="true" />
            <span>Este horário está livre: dá para mudar tudo, desativar ou excluir.</span>
          </p>
        )}

        {fixedTeacherId === undefined && (
          <Label className={stackedField}>
            Professor *
            <NativeSelect value={form.teacherId} disabled={hasStudents} onChange={(event) => change({ teacherId: event.target.value })}>
              <option value="">Escolha o professor</option>
              {choices.map((teacher) => (
                <option key={teacher.id} value={teacher.id}>
                  {teacher.name}
                </option>
              ))}
            </NativeSelect>
            {hasStudents && <span className="text-[13px] font-normal text-muted-foreground">Para trocar o professor, tire os alunos antes nas matrículas.</span>}
          </Label>
        )}

        <div className="grid grid-cols-2 gap-3">
          <Label className={stackedField}>
            Sala *
            <NativeSelect value={form.roomId} onChange={(event) => change({ roomId: event.target.value })}>
              <option value="">Escolha a sala</option>
              {rooms.map((room) => (
                <option key={room.id} value={room.id}>
                  {room.name}
                </option>
              ))}
            </NativeSelect>
          </Label>
          <Label className={stackedField}>
            Dia da semana *
            <NativeSelect value={form.weekday} onChange={(event) => change({ weekday: event.target.value })}>
              {WEEKDAY_ORDER.map((weekday) => (
                <option key={weekday} value={weekday}>
                  {capitalized(weekdayName(weekday))}
                </option>
              ))}
            </NativeSelect>
          </Label>
          <Label className={stackedField}>
            Início *
            <Input type="time" step={300} value={form.startTime} onChange={(event) => change({ startTime: event.target.value })} />
          </Label>
          <Label className={stackedField}>
            Duração
            <NativeSelect value={form.durationMin} onChange={(event) => change({ durationMin: event.target.value })}>
              {durationOptions(slot?.durationMin).map((minutes) => (
                <option key={minutes} value={minutes}>
                  {durationLabel(minutes)}
                </option>
              ))}
            </NativeSelect>
          </Label>
        </div>

        <fieldset className="m-0 flex flex-col gap-1.5 border-0 p-0">
          <legend className="mb-1.5 p-0 text-sm font-medium">Tipo</legend>
          <div className="grid grid-cols-2 overflow-hidden rounded-xl border border-line-strong" role="group" aria-label="Tipo">
            {(['individual', 'group'] as const).map((kind) => (
              <button
                key={kind}
                type="button"
                aria-pressed={form.kind === kind}
                onClick={() => chooseKind(kind)}
                className={cn('h-11 cursor-pointer text-[15px] font-semibold transition-colors hover:bg-accent aria-pressed:bg-primary aria-pressed:hover:bg-primary')}
              >
                {kind === 'individual' ? 'Individual' : 'Grupo'}
              </button>
            ))}
          </div>
        </fieldset>

        {form.kind === 'group' && (
          <Label className={stackedField}>
            Vagas *
            <Input type="number" inputMode="numeric" min={Math.max(2, taken)} max={MAX_GROUP_CAPACITY} value={form.capacity} onChange={(event) => change({ capacity: event.target.value })} />
            <span className="text-[13px] font-normal text-muted-foreground">
              Turma de grupo tem de 2 a {MAX_GROUP_CAPACITY} vagas{hasStudents ? `, e nunca menos que os ${taken} alunos de hoje` : ''}.
            </span>
          </Label>
        )}

        <div className="flex items-center justify-between gap-4 rounded-xl border border-line px-3.5 py-2.5">
          <Label htmlFor="slot-active" className="flex-col items-start gap-0.5 leading-snug font-normal">
            <span className="text-[15px] font-semibold">Horário ativo</span>
            <span className="text-[13px] text-muted-foreground">{hasStudents ? 'Só dá para desativar sem alunos.' : 'Desligue quando o horário deixar de existir.'}</span>
          </Label>
          <Switch id="slot-active" checked={form.active} disabled={hasStudents} onCheckedChange={(active) => change({ active })} />
        </div>

        {slot && (
          <ul className="m-0 flex list-none flex-col gap-1.5 p-0 text-[13px] text-muted-foreground">
            <li className="flex gap-2">
              <Repeat size={15} className="mt-0.5 shrink-0 text-accent-strong" aria-hidden="true" />
              <span>
                Vale <b>toda semana, a partir de hoje ({dayMonth(today)})</b>. Aulas passadas não mudam.
              </span>
            </li>
            <li className="flex gap-2">
              <Repeat size={15} className="mt-0.5 shrink-0 text-accent-strong" aria-hidden="true" />
              <span>Aulas futuras ainda sem registro são refeitas no novo dia, hora ou sala. As já registradas ou canceladas ficam como estão.</span>
            </li>
            {hasStudents && (
              <li className="flex gap-2">
                <Repeat size={15} className="mt-0.5 shrink-0 text-accent-strong" aria-hidden="true" />
                <span>Mudou dia, hora ou sala? Os alunos vão junto e o professor continua o mesmo.</span>
              </li>
            )}
          </ul>
        )}

        {error && (
          <p role="alert" className="m-0 text-danger">
            {error}
          </p>
        )}

        {confirmingDelete ? (
          <div className="flex flex-col gap-3 rounded-xl border border-danger/40 bg-danger-soft p-3.5">
            <p className="m-0 text-sm text-danger-ink">Excluir este horário e as aulas futuras que ainda não têm registro? Isso não dá para desfazer.</p>
            <div className="flex justify-end gap-3">
              <Button type="button" variant="ghost" disabled={saving} onClick={() => setConfirmingDelete(false)}>
                Voltar
              </Button>
              <Button type="button" variant="destructive" disabled={saving} onClick={() => void run(onDelete)}>
                Excluir horário
              </Button>
            </div>
          </div>
        ) : (
          <div className="flex flex-wrap items-center justify-between gap-3">
            {slot ? (
              <Button type="button" variant="ghost" className="px-1 text-danger" disabled={hasStudents || saving} onClick={() => setConfirmingDelete(true)}>
                Excluir horário
              </Button>
            ) : (
              <span />
            )}
            <div className="flex gap-3">
              <Button type="button" variant="secondary" onClick={onClose}>
                Cancelar
              </Button>
              <Button type="submit" disabled={saving}>
                Salvar
              </Button>
            </div>
          </div>
        )}
        {slot && hasStudents && <p className="m-0 text-right text-[13px] text-muted-foreground">Excluir fica bloqueado com aluno matriculado.</p>}
      </form>
    </Modal>
  )
}
