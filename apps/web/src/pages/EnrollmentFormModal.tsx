import { useEffect, useMemo, useState, type FormEvent } from 'react'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { Modal } from '../components/Modal'
import {
  dayOfMonth,
  eligibleSlots,
  formatMoneyInput,
  parseMoneyInput,
  suggestedFee,
  type InstrumentOption,
  type PlanOption,
} from '../lib/enrollmentForm'
import { slotLabel } from '../lib/schedule'
import { todayIso } from '../lib/months'
import { CatalogGateway, type TeacherOption } from './catalogGateway'
import type { SaveEnrollment } from './enrollmentsGateway'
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
  onSubmit: (enrollment: SaveEnrollment) => Promise<string | null>
  onClose: () => void
}

const FIELD = 'min-h-11 rounded-xl border-[1.5px] border-ink bg-surface px-3 text-[15px]'

export function EnrollmentFormModal({ onSubmit, onClose }: EnrollmentFormModalProps) {
  const { api } = useAuth()
  const [catalog, setCatalog] = useState<Catalog | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [studentId, setStudentId] = useState('')
  const [instrumentId, setInstrumentId] = useState('')
  const [teacherId, setTeacherId] = useState('')
  const [planId, setPlanId] = useState('')
  const [fee, setFee] = useState('')
  const [feeTouched, setFeeTouched] = useState(false)
  const [startDate, setStartDate] = useState(todayIso)
  const [dueDay, setDueDay] = useState(String(dayOfMonth(todayIso())))
  const [dueDayTouched, setDueDayTouched] = useState(false)
  const [slotIds, setSlotIds] = useState<number[]>([])
  const [active, setActive] = useState(true)
  const [saving, setSaving] = useState(false)

  useEffect(() => {
    const catalogApi = new CatalogGateway(api)
    Promise.all([new StudentsGateway(api).list(), catalogApi.instruments(), catalogApi.plans(), catalogApi.teachers(), new SlotsGateway(api).list()])
      .then(([students, instruments, plans, teachers, slots]) => setCatalog({ students, instruments, plans, teachers, slots }))
      .catch((failure: unknown) => setError(failure instanceof ApiError ? failure.message : 'Não foi possível carregar os dados do formulário.'))
  }, [api])

  const plan = catalog?.plans.find((item) => item.id === Number(planId))
  const instrument = catalog?.instruments.find((item) => item.id === Number(instrumentId))
  const teachers = useMemo(
    () => (catalog?.teachers ?? []).filter((teacher) => teacher.active && (instrumentId === '' || teacher.instruments.some((item) => item.id === Number(instrumentId)))),
    [catalog, instrumentId],
  )
  const slots = useMemo(() => eligibleSlots(catalog?.slots ?? [], teacherId === '' ? null : Number(teacherId), null), [catalog, teacherId])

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
    if (monthlyFee === null || monthlyFee <= 0) return setError('A mensalidade precisa ser maior que zero.')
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
      monthlyFee,
      startDate,
      dueDay: day,
      status: active ? 'active' : 'ended',
      slotIds,
    })
    setSaving(false)
    if (failure) setError(failure)
  }

  return (
    <Modal title="Nova matrícula" onClose={onClose}>
      {!catalog && !error && <p className="text-muted">Carregando...</p>}
      {!catalog && error && (
        <p role="alert" className="text-danger">
          {error}
        </p>
      )}
      {catalog && (
        <form onSubmit={submit} className="flex flex-col gap-4">
          <label className="flex flex-col gap-1">
            Aluno *
            <select className={FIELD} value={studentId} onChange={(event) => setStudentId(event.target.value)}>
              <option value="">Escolha o aluno</option>
              {catalog.students.filter((student) => student.active).map((student) => (
                <option key={student.id} value={student.id}>
                  {student.name}
                </option>
              ))}
            </select>
          </label>
          <label className="flex flex-col gap-1">
            Instrumento *
            <select
              className={FIELD}
              value={instrumentId}
              onChange={(event) => {
                setInstrumentId(event.target.value)
                setTeacherId('')
                setSlotIds([])
              }}
            >
              <option value="">Escolha o instrumento</option>
              {catalog.instruments.map((item) => (
                <option key={item.id} value={item.id}>
                  {item.name}
                </option>
              ))}
            </select>
          </label>
          <label className="flex flex-col gap-1">
            Professor *
            <select
              className={FIELD}
              value={teacherId}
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
            </select>
          </label>
          <label className="flex flex-col gap-1">
            Plano *
            <select className={FIELD} value={planId} onChange={(event) => setPlanId(event.target.value)}>
              <option value="">Escolha o plano</option>
              {catalog.plans.map((item) => (
                <option key={item.id} value={item.id}>
                  {item.name} ({item.classesPerWeek}x por semana)
                </option>
              ))}
            </select>
          </label>
          <label className="flex flex-col gap-1">
            Mensalidade *
            <input
              inputMode="decimal"
              className={FIELD}
              value={fee}
              onChange={(event) => {
                setFeeTouched(true)
                setFee(event.target.value)
              }}
            />
            <span className="text-[13px] text-muted">Sugerida pelo plano e instrumento; pode ajustar</span>
          </label>
          <label className="flex flex-col gap-1">
            Início
            <input
              type="date"
              className={FIELD}
              value={startDate}
              onChange={(event) => {
                setStartDate(event.target.value)
                if (!dueDayTouched && event.target.value) setDueDay(String(dayOfMonth(event.target.value)))
              }}
            />
          </label>
          <label className="flex flex-col gap-1">
            Dia do vencimento
            <input
              inputMode="numeric"
              className={FIELD}
              value={dueDay}
              onChange={(event) => {
                setDueDayTouched(true)
                setDueDay(event.target.value)
              }}
            />
            <span className="text-[13px] text-muted">Por padrão, o dia em que o aluno começou</span>
          </label>
          <fieldset className="flex flex-col gap-2 rounded-xl border-[1.5px] border-ink p-3">
            <legend className="px-1 text-sm font-semibold">Horários{plan ? ` · escolha ${plan.classesPerWeek}` : ''}</legend>
            {!teacherId && <p className="m-0 text-sm text-muted">Escolha o professor para ver os horários livres.</p>}
            {teacherId && slots.length === 0 && <p className="m-0 text-sm text-muted">Esse professor não tem horário livre.</p>}
            {slots.map((slot) => (
              <label key={slot.id} className="flex min-h-11 items-center gap-3">
                <input type="checkbox" className="size-5 accent-ink" checked={slotIds.includes(slot.id)} onChange={() => toggleSlot(slot.id)} />
                {slotLabel(slot.weekday, slot.startTime)} · {slot.roomName}
              </label>
            ))}
          </fieldset>
          <label className="flex items-center justify-between gap-3">
            <span>
              Matrícula ativa
              <span className="block text-[13px] text-muted">Desligue quando o aluno parar este instrumento</span>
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
            <button type="submit" disabled={saving} className="min-h-11 rounded-xl border-[1.5px] border-ink bg-accent px-5 font-semibold disabled:opacity-50">
              Salvar
            </button>
          </div>
        </form>
      )}
    </Modal>
  )
}
