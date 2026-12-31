import { DoorOpen, Drum, Guitar, ListChecks, Music, Piano, type LucideIcon } from 'lucide-react'
import { useCallback, useEffect, useMemo, useState, type ReactNode } from 'react'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { AddButton } from '../components/AddButton'
import { EmptyState } from '../components/EmptyState'
import { ListSkeleton } from '../components/LoadingSkeletons'
import { Badge } from '../components/ui/badge'
import { Button } from '../components/ui/button'
import { Tabs, TabsContent, TabsList, TabsTrigger } from '../components/ui/tabs'
import type { InstrumentOption, PlanOption } from '../lib/enrollmentForm'
import { instrumentNamesWithTier, instrumentStats, instructorsOf, planEnrollments, plural, priceLadder, roomStats } from '../lib/catalogStats'
import { formatMoney } from '../lib/money'
import { EnrollmentsGateway, type Enrollment, type FeeDifference } from './enrollmentsGateway'
import { SlotsGateway, type Slot } from './slotsGateway'
import { TeachersGateway, type Teacher } from './teachersGateway'
import { CatalogGateway, type Room, type SaveInstrument, type SavePlan, type SaveRoom } from './catalogGateway'
import { FeeReadjustmentModal } from './FeeReadjustmentModal'
import { InstrumentFormModal, PlanFormModal, RoomFormModal, type InstrumentContext } from './CatalogFormModals'
import { cn, fabClearance } from '../lib/utils'

type Section = 'instruments' | 'rooms' | 'plans'
type Editing = { section: Section; item: InstrumentOption | Room | PlanOption | null } | null

const ADD_LABEL: Record<Section, string> = {
  instruments: 'Novo instrumento',
  rooms: 'Nova sala',
  plans: 'Novo plano',
}

const cardGrid = 'list-enter m-0 grid list-none grid-cols-1 gap-3 p-0 pt-4 sm:grid-cols-2 xl:grid-cols-3'
const cardButton =
  'flex h-full w-full cursor-pointer flex-col gap-3 rounded-2xl border border-line bg-surface p-4 md:gap-4 md:p-5 text-left shadow-card transition-colors hover:border-line-strong hover:bg-ink/[.03] focus-visible:ring-[3px] focus-visible:ring-ring/50 focus-visible:outline-none'

function priceChanged(plan: PlanOption | null, body: SavePlan): boolean {
  return plan !== null && (plan.drumsPrice !== body.drumsPrice || plan.standardPrice !== body.standardPrice)
}

function instrumentIcon(name: string): LucideIcon {
  const key = name.toLowerCase()
  if (key.includes('bateria')) return Drum
  if (key.includes('violão') || key.includes('guitarra') || key.includes('baixo') || key.includes('ukulele')) return Guitar
  if (key.includes('teclado') || key.includes('piano')) return Piano
  return Music
}

function CardIcon({ icon: IconComponent }: { icon: LucideIcon }) {
  return (
    <span className="flex size-11 shrink-0 items-center justify-center rounded-full bg-primary">
      <IconComponent size={22} strokeWidth={1.7} aria-hidden="true" />
    </span>
  )
}

function CardFooter({ children }: { children: ReactNode }) {
  return <span className="mt-auto border-t border-line pt-3 text-sm text-muted-foreground">{children}</span>
}

function PriceBlock({ label, value }: { label: string; value: number }) {
  return (
    <span className="rounded-xl bg-neutral-soft px-3 py-2.5">
      <span className="block text-xs text-muted-foreground">{label}</span>
      <span className="block text-xl font-semibold tabular-nums">{formatMoney(value)}</span>
    </span>
  )
}

const TRIGGER =
  'h-11 flex-1 sm:flex-none cursor-pointer rounded-t-xl rounded-b-none px-2 sm:px-5 text-[15px] font-medium data-[state=active]:bg-ink data-[state=active]:text-background group-data-[variant=line]/tabs-list:data-[state=active]:bg-ink group-data-[variant=line]/tabs-list:data-[state=active]:text-background after:hidden'

export function CatalogPage() {
  const { api, profile, activeRole } = useAuth()
  const isOwner = activeRole === 'owner'
  const gateway = useMemo(() => new CatalogGateway(api), [api])
  const enrollmentsGateway = useMemo(() => new EnrollmentsGateway(api), [api])
  const slotsGateway = useMemo(() => new SlotsGateway(api), [api])
  const teachersGateway = useMemo(() => new TeachersGateway(api), [api])
  const [instruments, setInstruments] = useState<InstrumentOption[] | null>(null)
  const [rooms, setRooms] = useState<Room[]>([])
  const [plans, setPlans] = useState<PlanOption[]>([])
  const [enrollments, setEnrollments] = useState<Enrollment[]>([])
  const [slots, setSlots] = useState<Slot[]>([])
  const [teachers, setTeachers] = useState<Teacher[]>([])
  const [error, setError] = useState<string | null>(null)
  const [section, setSection] = useState<Section>('instruments')
  const [editing, setEditing] = useState<Editing>(null)
  const [differences, setDifferences] = useState<FeeDifference[]>([])
  const [readjusting, setReadjusting] = useState(false)

  const load = useCallback(async () => {
    setError(null)
    try {
      const [instrumentList, roomList, planList, enrollmentList, slotList, teacherList] = await Promise.all([
        gateway.instruments(),
        gateway.rooms(),
        gateway.plans(),
        enrollmentsGateway.list(),
        slotsGateway.list(),
        teachersGateway.list(),
      ])
      setInstruments(instrumentList)
      setRooms(roomList)
      setPlans(planList)
      setEnrollments(enrollmentList)
      setSlots(slotList)
      setTeachers(teacherList)
      setDifferences(isOwner ? await enrollmentsGateway.feeDifferences().catch(() => []) : [])
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : 'Não foi possível carregar o catálogo.')
    }
  }, [gateway, enrollmentsGateway, slotsGateway, teachersGateway, isOwner])

  useEffect(() => {
    if (profile) void load()
  }, [profile, load])

  async function save(action: () => Promise<unknown>, fallback: string, offerReadjustment = false) {
    try {
      await action()
    } catch (failure) {
      return failure instanceof ApiError ? failure.message : fallback
    }
    setEditing(null)
    await load()
    if (offerReadjustment) setReadjusting(true)
    return null
  }

  const idOf = (item: { id: number } | null) => item?.id ?? null

  function instrumentContext(instrument: InstrumentOption | null): InstrumentContext | undefined {
    if (!instrument || !instruments) return undefined
    return {
      plans,
      sameTier: (tier) => instrumentNamesWithTier(instruments, tier),
      teacherNames: instructorsOf(instrument, teachers).map((teacher) => teacher.name),
      activeStudents: instrumentStats(instrument, enrollments, teachers).students,
      onOpenPlans: () => {
        setEditing(null)
        setSection('plans')
      },
    }
  }

  return (
    <main className={cn('flex flex-col gap-6 px-5 md:px-0', fabClearance)}>
      <div className="flex flex-wrap items-end justify-between gap-4">
        <h1 className="m-0 font-display text-4xl font-medium tracking-tight md:text-5xl">Instrumentos, salas e planos</h1>
<AddButton label={ADD_LABEL[section]} onClick={() => setEditing({ section, item: null })} hidden={(section === 'instruments' ? instruments : section === 'rooms' ? rooms : plans)?.length === 0} />
      </div>
      {error && (
        <p role="alert" className="text-danger">
          {error}
        </p>
      )}
      {!error && instruments === null && <ListSkeleton rows={3} />}
      {instruments && (
        <Tabs value={section} onValueChange={(value) => setSection(value as Section)}>
          <TabsList variant="line" className="h-auto w-full justify-start gap-1 rounded-none border-b border-line p-0">
            <TabsTrigger value="instruments" className={TRIGGER}>
              Instrumentos
              <span className="rounded-full bg-current/15 px-2 text-xs tabular-nums">{instruments.length}</span>
            </TabsTrigger>
            <TabsTrigger value="rooms" className={TRIGGER}>
              Salas
              <span className="rounded-full bg-current/15 px-2 text-xs tabular-nums">{rooms.length}</span>
            </TabsTrigger>
            <TabsTrigger value="plans" className={TRIGGER}>
              Planos
              <span className="rounded-full bg-current/15 px-2 text-xs tabular-nums">{plans.length}</span>
            </TabsTrigger>
          </TabsList>
          <TabsContent value="instruments">
            {instruments.length === 0 && (
              <EmptyState
                icon={Music}
                title="Nenhum instrumento cadastrado"
                hint="Cadastre os instrumentos que a escola ensina."
                action={{ label: 'Novo instrumento', onClick: () => setEditing({ section: 'instruments', item: null }) }}
              />
            )}
            <ul className={cardGrid}>
              {instruments.map((item) => {
                const stats = instrumentStats(item, enrollments, teachers)
                return (
                  <li key={item.id}>
                    <button type="button" onClick={() => setEditing({ section: 'instruments', item })} className={cardButton}>
                      <span className="flex items-center gap-3">
                        <CardIcon icon={instrumentIcon(item.name)} />
                        <span className="min-w-0 flex-1 truncate text-lg font-semibold">{item.name}</span>
                        {item.priceTier === 'drums' && <Badge variant="warning">Preço de bateria</Badge>}
                      </span>
                      <span className="flex flex-col gap-1 text-sm text-muted-foreground">
                        {priceLadder(item, plans).map((step) => (
                          <span key={step.classesPerWeek} className="flex justify-between gap-3">
                            <span>{step.classesPerWeek}x por semana</span>
                            <span className="font-semibold text-foreground tabular-nums">{formatMoney(step.price)}</span>
                          </span>
                        ))}
                      </span>
                      <CardFooter>
                        {plural(stats.students, 'aluno', 'alunos')} · {plural(stats.teachers, 'professor', 'professores')}
                      </CardFooter>
                    </button>
                  </li>
                )
              })}
            </ul>
          </TabsContent>
          <TabsContent value="rooms">
            {rooms.length === 0 && (
              <EmptyState
                icon={DoorOpen}
                title="Nenhuma sala cadastrada"
                hint="Cadastre as salas para organizar os horários."
                action={{ label: 'Nova sala', onClick: () => setEditing({ section: 'rooms', item: null }) }}
              />
            )}
            <ul className={cardGrid}>
              {rooms.map((item) => {
                const stats = roomStats(item.id, slots)
                const percent = stats.seats === 0 ? 0 : Math.round((stats.students / stats.seats) * 100)
                return (
                  <li key={item.id}>
                    <button type="button" onClick={() => setEditing({ section: 'rooms', item })} className={cardButton}>
                      <span className="flex items-center gap-3">
                        <CardIcon icon={DoorOpen} />
                        <span className="min-w-0 flex-1 truncate text-lg font-semibold">{item.name}</span>
                      </span>
                      <span className="flex flex-col gap-2">
                        <span className="flex justify-between text-sm text-muted-foreground">
                          <span>Vagas ocupadas</span>
                          <span className="font-semibold text-foreground tabular-nums">
                            {stats.students} de {stats.seats}
                          </span>
                        </span>
                        <span className="h-2 overflow-hidden rounded-full bg-neutral-soft" aria-hidden="true">
                          <span className="block h-full rounded-full bg-primary" style={{ width: `${percent}%` }} />
                        </span>
                      </span>
                      <CardFooter>{plural(stats.slots, 'horário', 'horários')} na semana</CardFooter>
                    </button>
                  </li>
                )
              })}
            </ul>
          </TabsContent>
          <TabsContent value="plans">
            {differences.length > 0 && (
              <div className="mt-4 flex flex-wrap items-center justify-between gap-3 rounded-xl bg-warning-soft px-4 py-3 text-warning-ink">
                <span>
                  <b>{plural(differences.length, 'matrícula está', 'matrículas estão')}</b> com valor diferente do preço atual do plano.
                </span>
                <Button type="button" onClick={() => setReadjusting(true)}>
                  Reajustar mensalidades
                </Button>
              </div>
            )}
            {plans.length === 0 && (
              <EmptyState
                icon={ListChecks}
                title="Nenhum plano cadastrado"
                hint="Os planos definem quantas aulas por semana e o preço da mensalidade."
                action={{ label: 'Novo plano', onClick: () => setEditing({ section: 'plans', item: null }) }}
              />
            )}
            <ul className={cardGrid}>
              {[...plans]
                .sort((a, b) => a.classesPerWeek - b.classesPerWeek)
                .map((item) => (
                  <li key={item.id}>
                    <button type="button" onClick={() => setEditing({ section: 'plans', item })} className={cardButton}>
                      <span className="flex items-center gap-3">
                        <CardIcon icon={ListChecks} />
                        <span className="min-w-0 flex-1">
                          <span className="block truncate text-lg font-semibold">{item.name}</span>
                          <span className="block text-sm text-muted-foreground">{item.classesPerWeek}x por semana</span>
                        </span>
                      </span>
                      <span className="grid grid-cols-2 gap-3">
                        <PriceBlock label="Bateria" value={item.drumsPrice} />
                        <PriceBlock label="Demais" value={item.standardPrice} />
                      </span>
                      <CardFooter>{plural(planEnrollments(item, enrollments), 'matrícula ativa', 'matrículas ativas')}</CardFooter>
                    </button>
                  </li>
                ))}
            </ul>
          </TabsContent>
        </Tabs>
      )}
      {editing?.section === 'instruments' && (
        <InstrumentFormModal
          instrument={editing.item as InstrumentOption | null}
          context={instrumentContext(editing.item as InstrumentOption | null)}
          onSubmit={(body: SaveInstrument) => save(() => gateway.saveInstrument(idOf(editing.item as InstrumentOption | null), body), 'Não foi possível salvar o instrumento.')}
          onDelete={() => save(() => gateway.removeInstrument((editing.item as InstrumentOption).id), 'Não foi possível excluir o instrumento.')}
          onClose={() => setEditing(null)}
        />
      )}
      {editing?.section === 'rooms' && (
        <RoomFormModal
          room={editing.item as Room | null}
          onSubmit={(body: SaveRoom) => save(() => gateway.saveRoom(idOf(editing.item as Room | null), body), 'Não foi possível salvar a sala.')}
          onDelete={() => save(() => gateway.removeRoom((editing.item as Room).id), 'Não foi possível excluir a sala.')}
          onClose={() => setEditing(null)}
        />
      )}
      {readjusting && differences.length > 0 && (
        <FeeReadjustmentModal
          differences={differences}
          onClose={() => setReadjusting(false)}
          onDone={() => {
            setReadjusting(false)
            void load()
          }}
        />
      )}
      {editing?.section === 'plans' && (
        <PlanFormModal
          plan={editing.item as PlanOption | null}
          onSubmit={(body: SavePlan) =>
            save(() => gateway.savePlan(idOf(editing.item as PlanOption | null), body), 'Não foi possível salvar o plano.', priceChanged(editing.item as PlanOption | null, body))
          }
          onDelete={() => save(() => gateway.removePlan((editing.item as PlanOption).id), 'Não foi possível excluir o plano.')}
          onClose={() => setEditing(null)}
        />
      )}
    </main>
  )
}
