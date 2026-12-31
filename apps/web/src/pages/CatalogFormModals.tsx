import { stackedField } from '@/lib/utils'
import { useState, type FormEvent, type ReactNode } from 'react'
import { DeleteButton } from '../components/DeleteButton'
import { Modal } from '../components/Modal'
import { Button } from '../components/ui/button'
import { Input } from '../components/ui/input'
import { Label } from '../components/ui/label'
import { plural } from '../lib/catalogStats'
import { formatMoney } from '../lib/money'
import { formatMoneyInput, parseMoneyInput, type InstrumentOption, type PlanOption } from '../lib/enrollmentForm'
import type { Room, SaveInstrument, SavePlan, SaveRoom } from './catalogGateway'

interface FormShellProps {
  title: string
  error: string | null
  saving: boolean
  onSubmit: (event: FormEvent) => void
  onClose: () => void
  onDelete?: () => Promise<string | null>
  deleteTitle?: string
  deleteSubtitle?: string
  children: ReactNode
}

function FormShell({ title, error, saving, onSubmit, onClose, onDelete, deleteTitle, deleteSubtitle, children }: FormShellProps) {
  return (
    <Modal title={title} onClose={onClose}>
      <form onSubmit={onSubmit} className="flex flex-col gap-4">
        {children}
        {error && (
          <p role="alert" className="text-danger">
            {error}
          </p>
        )}
        <div className="flex items-center justify-between gap-3">
          {onDelete && deleteTitle ? <DeleteButton title={deleteTitle} subtitle={deleteSubtitle} onDelete={onDelete} /> : <span />}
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

function useSubmit(onSubmit: () => Promise<string | null> | string | null) {
  const [error, setError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)

  async function submit(event: FormEvent) {
    event.preventDefault()
    setSaving(true)
    const failure = await onSubmit()
    setSaving(false)
    setError(failure)
  }

  return { error, saving, submit }
}

export interface InstrumentContext {
  plans: PlanOption[]
  sameTier: (tier: SaveInstrument['priceTier']) => string[]
  teacherNames: string[]
  activeStudents: number
  onOpenPlans: () => void
}

interface InstrumentFormModalProps {
  instrument: InstrumentOption | null
  context?: InstrumentContext
  onSubmit: (instrument: SaveInstrument) => Promise<string | null>
  onDelete?: () => Promise<string | null>
  onClose: () => void
}

export function InstrumentFormModal({ instrument, context, onSubmit, onDelete, onClose }: InstrumentFormModalProps) {
  const [name, setName] = useState(instrument?.name ?? '')
  const [priceTier, setPriceTier] = useState<SaveInstrument['priceTier']>(instrument?.priceTier ?? 'standard')
  const { error, saving, submit } = useSubmit(() =>
    name.trim() === '' ? 'Informe o nome do instrumento.' : onSubmit({ name: name.trim(), priceTier }),
  )

  return (
    <FormShell title={instrument ? 'Editar instrumento' : 'Novo instrumento'} error={error} saving={saving} onSubmit={submit} onClose={onClose} onDelete={instrument ? onDelete : undefined} deleteTitle="Excluir instrumento" deleteSubtitle={instrument?.name}>
      <Label className={stackedField}>
        Nome *
        <Input value={name} onChange={(event) => setName(event.target.value)} />
      </Label>
      <fieldset className="m-0 border-0 p-0">
        <legend className="mb-2 p-0 text-sm font-medium">Qual preço do plano usar</legend>
        <div className="flex overflow-hidden rounded-xl border border-line shadow-card">
          {(
            [
              ['standard', 'Preço padrão'],
              ['drums', 'Preço de bateria'],
            ] as const
          ).map(([value, label]) => (
            <button
              key={value}
              type="button"
              aria-pressed={priceTier === value}
              onClick={() => setPriceTier(value)}
              className="min-h-11 cursor-pointer px-5 text-[15px] font-medium aria-pressed:bg-ink aria-pressed:text-background"
            >
              {label}
            </button>
          ))}
        </div>
      </fieldset>
      {instrument && context && <InstrumentFacts tier={priceTier} context={context} />}
    </FormShell>
  )
}

function InstrumentFacts({ tier, context }: { tier: SaveInstrument['priceTier']; context: InstrumentContext }) {
  const plans = [...context.plans].sort((a, b) => a.classesPerWeek - b.classesPerWeek)
  const sharing = context.sameTier(tier)
  return (
    <>
      {plans.length > 0 && (
        <section aria-label="Mensalidade por plano" className="flex flex-col gap-2">
          <h3 className="m-0 text-sm font-medium">Mensalidade por plano</h3>
          <dl className="m-0 flex flex-col gap-1.5">
            {plans.map((plan) => (
              <div key={plan.id} className="flex justify-between gap-4 text-[15px]">
                <dt className="text-muted-foreground">{plan.classesPerWeek}x por semana</dt>
                <dd className="m-0 font-semibold tabular-nums">{formatMoney(tier === 'drums' ? plan.drumsPrice : plan.standardPrice)}</dd>
              </div>
            ))}
          </dl>
          <p className="m-0 rounded-xl bg-neutral-soft p-3 text-sm leading-snug text-muted-foreground">
            Estes valores vêm dos planos e valem para todos os instrumentos de {tier === 'drums' ? 'preço de bateria' : 'preço padrão'}: {sharing.join(', ')}.{' '}
            <button type="button" onClick={context.onOpenPlans} className="cursor-pointer font-semibold text-foreground underline">
              Mudar nos planos
            </button>
          </p>
        </section>
      )}
      <section aria-label="Quem ensina e quem estuda" className="flex flex-col gap-2 text-sm">
        <h3 className="m-0 text-sm font-medium">Quem ensina e quem estuda</h3>
        {context.teacherNames.length > 0 ? (
          <ul className="m-0 flex list-none flex-wrap gap-2 p-0">
            {context.teacherNames.map((name) => (
              <li key={name} className="rounded-full bg-neutral-soft px-3 py-1 text-[13px] font-semibold text-muted-foreground">
                {name}
              </li>
            ))}
          </ul>
        ) : (
          <span className="text-muted-foreground">Nenhum professor ativo dá aula deste instrumento.</span>
        )}
        <span className="text-muted-foreground">{plural(context.activeStudents, 'aluno ativo', 'alunos ativos')}.</span>
      </section>
    </>
  )
}

interface RoomFormModalProps {
  room: Room | null
  onSubmit: (room: SaveRoom) => Promise<string | null>
  onDelete?: () => Promise<string | null>
  onClose: () => void
}

export function RoomFormModal({ room, onSubmit, onDelete, onClose }: RoomFormModalProps) {
  const [name, setName] = useState(room?.name ?? '')
  const { error, saving, submit } = useSubmit(() =>
    name.trim() === '' ? 'Informe o nome da sala.' : onSubmit({ name: name.trim() }),
  )

  return (
    <FormShell title={room ? 'Editar sala' : 'Nova sala'} error={error} saving={saving} onSubmit={submit} onClose={onClose} onDelete={room ? onDelete : undefined} deleteTitle="Excluir sala" deleteSubtitle={room?.name}>
      <Label className={stackedField}>
        Nome *
        <Input value={name} onChange={(event) => setName(event.target.value)} />
      </Label>
    </FormShell>
  )
}

interface PlanFormModalProps {
  plan: PlanOption | null
  onSubmit: (plan: SavePlan) => Promise<string | null>
  onDelete?: () => Promise<string | null>
  onClose: () => void
}

export function PlanFormModal({ plan, onSubmit, onDelete, onClose }: PlanFormModalProps) {
  const [name, setName] = useState(plan?.name ?? '')
  const [classes, setClasses] = useState(plan ? String(plan.classesPerWeek) : '')
  const [drums, setDrums] = useState(plan ? formatMoneyInput(plan.drumsPrice) : '')
  const [standard, setStandard] = useState(plan ? formatMoneyInput(plan.standardPrice) : '')
  const { error, saving, submit } = useSubmit(() => {
    const perWeek = Number(classes)
    const drumsPrice = parseMoneyInput(drums)
    const standardPrice = parseMoneyInput(standard)
    if (name.trim() === '') return 'Informe o nome do plano.'
    if (!Number.isInteger(perWeek) || perWeek < 1 || perWeek > 7) return 'As aulas por semana vão de 1 a 7.'
    if (drumsPrice === null || drumsPrice <= 0 || standardPrice === null || standardPrice <= 0) {
      return 'Informe os dois preços, maiores que zero.'
    }
    return onSubmit({ name: name.trim(), classesPerWeek: perWeek, drumsPrice, standardPrice })
  })

  return (
    <FormShell title={plan ? 'Editar plano' : 'Novo plano'} error={error} saving={saving} onSubmit={submit} onClose={onClose} onDelete={plan ? onDelete : undefined} deleteTitle="Excluir plano" deleteSubtitle={plan?.name}>
      <Label className={stackedField}>
        Nome *
        <Input value={name} onChange={(event) => setName(event.target.value)} />
      </Label>
      <Label className={stackedField}>
        Aulas por semana *
        <Input inputMode="numeric" value={classes} onChange={(event) => setClasses(event.target.value)} />
      </Label>
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
        <Label className={stackedField}>
          Mensalidade para bateria (R$) *
          <Input inputMode="decimal" value={drums} placeholder="0,00" onChange={(event) => setDrums(event.target.value)} />
        </Label>
        <Label className={stackedField}>
          Mensalidade para os demais instrumentos (R$) *
          <Input inputMode="decimal" value={standard} placeholder="0,00" onChange={(event) => setStandard(event.target.value)} />
        </Label>
      </div>
      <p className="m-0 text-sm text-muted-foreground">
        Mudar o preço vale só para matrículas novas. As matrículas e mensalidades que já existem continuam com o valor antigo.
      </p>
    </FormShell>
  )
}
