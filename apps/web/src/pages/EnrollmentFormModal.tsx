import { useEffect, useMemo, useState, type FormEvent } from 'react'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { DeleteButton } from '../components/DeleteButton'
import { Button } from '../components/ui/button'
import { Checkbox } from '../components/ui/checkbox'
import { Dialog, DialogContent, DialogFooter, DialogTitle } from '../components/ui/dialog'
import { Input } from '../components/ui/input'
import { Label } from '../components/ui/label'
import { NativeSelect } from '../components/ui/native-select'
import { Switch } from '../components/ui/switch'
import {
  dayOfMonth,
  eligibleSlots,
  formatMoneyInput,
  parseMoneyInput,
  suggestedFee,
  type InstrumentOption,
  type PlanOption,
} from '../lib/enrollmentForm'
import { formatMoney } from '../lib/money'
import { stackedField } from '../lib/utils'
import { slotLabel } from '../lib/schedule'
import { todayIso } from '../lib/months'
import { CatalogGateway, type TeacherOption } from './catalogGateway'
import type { Enrollment, SaveEnrollment } from './enrollmentsGateway'
import { SlotsGateway, type Slot } from './slotsGateway'
import { StudentsGateway, type Student } from './studentsGateway'

interface Catalog {
  students: Student[]
  instruments: InstrumentOption[]
  plans: PlanOption[]
  teachers: TeacherOption[]
  slots: Slot[]
}

interface EnrollmentFormModalProps {
  enrollment?: Enrollment
  prefill?: { studentId: number; instrumentId: number | null; teacherId: number | null }
  slotPrefill?: { slotId: number; teacherId: number | null }
  onSubmit: (enrollment: SaveEnrollment) => Promise<string | null>
  onDelete?: (enrollment: Enrollment) => Promise<string | null>
  onClose: () => void
}

export function EnrollmentFormModal({ enrollment, prefill, slotPrefill, onSubmit, onDelete, onClose }: EnrollmentFormModalProps) {
  const { api, profile, activeRole, can } = useAuth()
  const isOwner = activeRole === 'owner'
  const showFee = can('enrollment_fee_view')
  const canEnd = can('enrollments_end_delete')
  const [catalog, setCatalog] = useState<Catalog | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [studentId, setStudentId] = useState(enrollment ? String(enrollment.studentId) : prefill ? String(prefill.studentId) : '')
  const [instrumentId, setInstrumentId] = useState(enrollment ? String(enrollment.instrumentId) : prefill?.instrumentId ? String(prefill.instrumentId) : '')
  const ownTeacherId = !isOwner && profile?.teacherId ? String(profile.teacherId) : ''
  const [teacherId, setTeacherId] = useState(ownTeacherId || (enrollment ? String(enrollment.teacherId) : (prefill?.teacherId ?? slotPrefill?.teacherId) ? String(prefill?.teacherId ?? slotPrefill?.teacherId) : ''))
  const [planId, setPlanId] = useState(enrollment ? String(enrollment.planId) : '')
  const [fee, setFee] = useState(enrollment?.monthlyFee != null ? formatMoneyInput(enrollment.monthlyFee) : '')
  const [feeTouched, setFeeTouched] = useState(enrollment !== undefined)
  const [startDate, setStartDate] = useState(enrollment?.startDate ?? todayIso())
  const [dueDay, setDueDay] = useState(String(enrollment?.dueDay ?? dayOfMonth(todayIso())))
  const [dueDayTouched, setDueDayTouched] = useState(enrollment !== undefined)
  const [slotIds, setSlotIds] = useState<number[]>(enrollment ? enrollment.slots.map((slot) => slot.id) : slotPrefill ? [slotPrefill.slotId] : [])
  const [active, setActive] = useState(enrollment ? enrollment.status === 'active' : true)
  const [saving, setSaving] = useState(false)

  useEffect(() => {
    const catalogApi = new CatalogGateway(api)
    const teacherList = isOwner ? catalogApi.teachers() : Promise.resolve<TeacherOption[]>([])
    Promise.all([new StudentsGateway(api).list(), catalogApi.instruments(), catalogApi.plans(), teacherList, new SlotsGateway(api).list()])
      .then(([students, instruments, plans, teachers, slots]) =>
        setCatalog({
          students,
          instruments,
          plans,
          slots,
          teachers: isOwner || !profile?.teacherId ? teachers : [{ id: profile.teacherId, name: profile.name, active: true, instruments }],
        }),
      )
      .catch((failure: unknown) => setError(failure instanceof ApiError ? failure.message : 'Não foi possível carregar os dados do formulário.'))
  }, [api, isOwner, profile])

  const plan = catalog?.plans.find((item) => item.id === Number(planId))
  const instrument = catalog?.instruments.find((item) => item.id === Number(instrumentId))
  const teachers = useMemo(
    () => (catalog?.teachers ?? []).filter((teacher) => (teacher.active || teacher.id === enrollment?.teacherId) && (instrumentId === '' || teacher.instruments.some((item) => item.id === Number(instrumentId)))),
    [catalog, instrumentId],
  )
  const slots = useMemo(() => eligibleSlots(catalog?.slots ?? [], teacherId === '' ? null : Number(teacherId), enrollment?.id ?? null), [catalog, teacherId, enrollment])

  const planFee = suggestedFee(plan, instrument)
  const typedFee = parseMoneyInput(fee)
  const feeDiffersFromPlan = enrollment !== undefined && planFee !== null && typedFee !== null && typedFee !== planFee

  useEffect(() => {
    if (feeTouched) return
    const suggestion = suggestedFee(plan, instrument)
    setFee(suggestion === null ? '' : formatMoneyInput(suggestion))
  }, [plan, instrument, feeTouched])

  function toggleSlot(id: number) {
    setSlotIds((current) => (current.includes(id) ? current.filter((item) => item !== id) : [...current, id]))
  }

  async function submit(event: FormEvent) {
    event.preventDefault()
    const monthlyFee = parseMoneyInput(fee)
    if (!studentId) return setError('Escolha o aluno.')
    if (!instrumentId) return setError('Escolha o instrumento.')
    if (!teacherId) return setError('Escolha o professor.')
    if (!plan) return setError('Escolha o plano.')
    if (showFee && (monthlyFee === null || monthlyFee <= 0)) return setError('A mensalidade precisa ser maior que zero.')
    const day = Number(dueDay)
    if (!Number.isInteger(day) || day < 1 || day > 31) return setError('O dia de vencimento vai de 1 a 31.')
    if (active && slotIds.length !== plan.classesPerWeek) {
      return setError(`O plano tem ${plan.classesPerWeek} aula(s) por semana: escolha ${plan.classesPerWeek} horário(s).`)
    }
    setError(null)
    setSaving(true)
    const failure = await onSubmit({
      studentId: Number(studentId),
      instrumentId: Number(instrumentId),
      teacherId: Number(teacherId),
      planId: plan.id,
      monthlyFee: showFee ? (monthlyFee ?? 0) : 0,
      startDate,
      dueDay: day,
      status: active ? 'active' : 'ended',
      slotIds,
    })
    setSaving(false)
    if (failure) setError(failure)
  }

  return (
    <Dialog open onOpenChange={(open) => !open && onClose()}>
      <DialogContent aria-describedby={undefined}>
        <DialogTitle>{enrollment ? 'Editar matrícula' : 'Nova matrícula'}</DialogTitle>
        <div className="mt-4">
      {!catalog && !error && <p className="text-muted-foreground">Carregando...</p>}
      {!catalog && error && (
        <p role="alert" className="text-danger">
          {error}
        </p>
      )}
      {catalog && (
        <form onSubmit={submit} className="flex flex-col gap-4">
          <Label className={stackedField}>
            Aluno *
            <NativeSelect value={studentId} disabled={enrollment !== undefined} onChange={(event) => setStudentId(event.target.value)}>
              <option value="">Escolha o aluno</option>
              {catalog.students.filter((student) => student.active || student.id === Number(studentId)).map((student) => (
                <option key={student.id} value={student.id}>
                  {student.name}
                </option>
              ))}
            </NativeSelect>
          </Label>
          <Label className={stackedField}>
            Instrumento *
            <NativeSelect value={instrumentId}
              onChange={(event) => {
                const next = event.target.value
                setInstrumentId(next)
                setFeeTouched(false)
                const keepsTeacher = catalog?.teachers.some((teacher) => String(teacher.id) === teacherId && teacher.instruments.some((item) => String(item.id) === next))
                if (!keepsTeacher) {
                  setTeacherId('')
                  setSlotIds([])
                }
              }}
            >
              <option value="">Escolha o instrumento</option>
              {catalog.instruments.map((item) => (
                <option key={item.id} value={item.id}>
                  {item.name}
                </option>
              ))}
            </NativeSelect>
          </Label>
          {isOwner && (
          <Label className={stackedField}>
            Professor *
            <NativeSelect value={teacherId}
              onChange={(event) => {
                setTeacherId(event.target.value)
                setSlotIds([])
              }}
            >
              <option value="">Escolha o professor</option>
              {teachers.map((teacher) => (
                <option key={teacher.id} value={teacher.id}>
                  {teacher.name}
                </option>
              ))}
            </NativeSelect>
          </Label>
          )}
          <Label className={stackedField}>
            Plano *
            <NativeSelect
              value={planId}
              onChange={(event) => {
                setPlanId(event.target.value)
                setFeeTouched(false)
              }}
            >
              <option value="">Escolha o plano</option>
              {catalog.plans.map((item) => (
                <option key={item.id} value={item.id}>
                  {item.name} ({item.classesPerWeek}x por semana)
                </option>
              ))}
            </NativeSelect>
          </Label>
          {showFee && (
          <Label className={stackedField}>
            Mensalidade *
            <Input
              inputMode="decimal"
              value={fee}
              onChange={(event) => {
                setFeeTouched(true)
                setFee(event.target.value)
              }}
            />
            <span className="text-[13px] text-muted-foreground">Sugerida pelo plano e instrumento; pode ajustar</span>
          </Label>
          )}
          {showFee && feeDiffersFromPlan && plan && planFee !== null && (
            <div role="note" className="flex flex-wrap items-center justify-between gap-2 rounded-xl bg-warning-soft px-3 py-2 text-sm text-warning-ink">
              <span>
                Hoje o plano {plan.name} custa <b>{formatMoney(planFee)}</b>. Esta matrícula está com {formatMoney(typedFee ?? 0)}.
              </span>
              <Button
                type="button"
                size="sm"
                onClick={() => {
                  setFee(formatMoneyInput(planFee))
                  setFeeTouched(false)
                }}
              >
                Usar {formatMoney(planFee)}
              </Button>
              <span className="basis-full text-[13px]">Se o valor foi combinado à parte, é só deixar como está.</span>
            </div>
          )}
          <Label className={stackedField}>
            Início
            <Input
              type="date"
              value={startDate}
              onChange={(event) => {
                setStartDate(event.target.value)
                if (!dueDayTouched && event.target.value) setDueDay(String(dayOfMonth(event.target.value)))
              }}
            />
          </Label>
          <Label className={stackedField}>
            Dia do vencimento
            <Input
              inputMode="numeric"
              value={dueDay}
              onChange={(event) => {
                setDueDayTouched(true)
                setDueDay(event.target.value)
              }}
            />
            <span className="text-[13px] text-muted-foreground">Por padrão, o dia em que o aluno começou</span>
          </Label>
          <fieldset className="flex flex-col gap-2 rounded-xl border border-line shadow-card p-3">
            <legend className="px-1 text-sm font-semibold">Horários{plan ? ` · escolha ${plan.classesPerWeek}` : ''}</legend>
            {!teacherId && <p className="m-0 text-sm text-muted-foreground">Escolha o professor para ver os horários livres.</p>}
            {teacherId && slots.length === 0 && <p className="m-0 text-sm text-muted-foreground">Esse professor não tem horário livre.</p>}
            {slots.map((slot) => (
              <Label key={slot.id} className="min-h-11 flex-row items-center gap-3 font-normal">
                <Checkbox checked={slotIds.includes(slot.id)} onCheckedChange={() => toggleSlot(slot.id)} />
                {slotLabel(slot.weekday, slot.startTime)} · {slot.roomName}
              </Label>
            ))}
          </fieldset>
          {(isOwner || canEnd) && (
          <Label className="flex-row items-center justify-between gap-3 font-normal">
            <span>
              Matrícula ativa
              <span className="block text-[13px] text-muted-foreground">Desligue quando o aluno parar este instrumento</span>
            </span>
            <Switch checked={active} onCheckedChange={setActive} />
          </Label>
          )}
          {error && (
            <p role="alert" className="text-danger">
              {error}
            </p>
          )}
          <DialogFooter>
            {enrollment && onDelete && canEnd && (
              <span className="mr-auto">
                <DeleteButton title="Excluir matrícula" subtitle={`${enrollment.studentName} · ${enrollment.instrumentName}`} onDelete={() => onDelete(enrollment)} />
              </span>
            )}
            <Button type="button" variant="ghost" onClick={onClose}>
              Cancelar
            </Button>
            <Button type="submit" disabled={saving}>
              Salvar
            </Button>
          </DialogFooter>
        </form>
      )}
        </div>
      </DialogContent>
    </Dialog>
  )
}
