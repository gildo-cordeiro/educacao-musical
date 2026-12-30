import { DoorOpen, ListChecks, Music, Plus } from 'lucide-react'
import { useCallback, useEffect, useMemo, useState } from 'react'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { EmptyState } from '../components/EmptyState'
import { ListSkeleton } from '../components/LoadingSkeletons'
import { Badge } from '../components/ui/badge'
import { Button } from '../components/ui/button'
import { Tabs, TabsContent, TabsList, TabsTrigger } from '../components/ui/tabs'
import type { InstrumentOption, PlanOption } from '../lib/enrollmentForm'
import { formatMoney } from '../lib/money'
import { listBox, listItems, listRow } from '../lib/utils'
import { CatalogGateway, type Room, type SaveInstrument, type SavePlan, type SaveRoom } from './catalogGateway'
import { InstrumentFormModal, PlanFormModal, RoomFormModal } from './CatalogFormModals'

type Section = 'instruments' | 'rooms' | 'plans'
type Editing = { section: Section; item: InstrumentOption | Room | PlanOption | null } | null

const ADD_LABEL: Record<Section, string> = {
  instruments: 'Novo instrumento',
  rooms: 'Nova sala',
  plans: 'Novo plano',
}

const TRIGGER =
  'h-11 flex-none cursor-pointer rounded-t-xl rounded-b-none px-5 text-[15px] font-medium data-[state=active]:bg-ink data-[state=active]:text-background group-data-[variant=line]/tabs-list:data-[state=active]:bg-ink group-data-[variant=line]/tabs-list:data-[state=active]:text-background after:hidden'

export function CatalogPage() {
  const { api, profile } = useAuth()
  const gateway = useMemo(() => new CatalogGateway(api), [api])
  const [instruments, setInstruments] = useState<InstrumentOption[] | null>(null)
  const [rooms, setRooms] = useState<Room[]>([])
  const [plans, setPlans] = useState<PlanOption[]>([])
  const [error, setError] = useState<string | null>(null)
  const [section, setSection] = useState<Section>('instruments')
  const [editing, setEditing] = useState<Editing>(null)

  const load = useCallback(async () => {
    setError(null)
    try {
      const [instrumentList, roomList, planList] = await Promise.all([gateway.instruments(), gateway.rooms(), gateway.plans()])
      setInstruments(instrumentList)
      setRooms(roomList)
      setPlans(planList)
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : 'Não foi possível carregar o catálogo.')
    }
  }, [gateway])

  useEffect(() => {
    if (profile) void load()
  }, [profile, load])

  async function save(action: () => Promise<unknown>, fallback: string) {
    try {
      await action()
    } catch (failure) {
      return failure instanceof ApiError ? failure.message : fallback
    }
    setEditing(null)
    await load()
    return null
  }

  const idOf = (item: { id: number } | null) => item?.id ?? null

  return (
    <main className="flex flex-col gap-6 px-5 md:px-0">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <h1 className="m-0 font-display text-4xl font-medium tracking-tight md:text-5xl">Instrumentos, salas e planos</h1>
        <Button
          className="fixed right-5 bottom-24 z-10 h-13 gap-2 rounded-2xl px-5 md:static md:h-11 md:rounded-xl md:px-4"
          onClick={() => setEditing({ section, item: null })}
        >
          <Plus size={20} strokeWidth={1.8} aria-hidden="true" className="md:hidden" />
          {ADD_LABEL[section]}
        </Button>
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
            </TabsTrigger>
            <TabsTrigger value="rooms" className={TRIGGER}>
              Salas
            </TabsTrigger>
            <TabsTrigger value="plans" className={TRIGGER}>
              Planos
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
            <div className={listBox}>
              <ul className={listItems}>
                {instruments.map((item) => (
                  <li key={item.id} className={listRow}>
                    <button
                      type="button"
                      onClick={() => setEditing({ section: 'instruments', item })}
                      className="flex min-h-14 w-full cursor-pointer items-center justify-between gap-3 p-3.5 text-left md:px-6"
                    >
                      <span className="text-base font-semibold">{item.name}</span>
                      <Badge variant={item.priceTier === 'drums' ? 'warning' : 'neutral'}>
                        {item.priceTier === 'drums' ? 'Preço de bateria' : 'Preço padrão'}
                      </Badge>
                    </button>
                  </li>
                ))}
              </ul>
            </div>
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
            <div className={listBox}>
              <ul className={listItems}>
                {rooms.map((item) => (
                  <li key={item.id} className={listRow}>
                    <button
                      type="button"
                      onClick={() => setEditing({ section: 'rooms', item })}
                      className="flex min-h-14 w-full cursor-pointer items-center p-3.5 text-left text-base font-semibold md:px-6"
                    >
                      {item.name}
                    </button>
                  </li>
                ))}
              </ul>
            </div>
          </TabsContent>
          <TabsContent value="plans">
            {plans.length === 0 && (
              <EmptyState
                icon={ListChecks}
                title="Nenhum plano cadastrado"
                hint="Os planos definem quantas aulas por semana e o preço da mensalidade."
                action={{ label: 'Novo plano', onClick: () => setEditing({ section: 'plans', item: null }) }}
              />
            )}
            <div className={listBox}>
              <ul className={listItems}>
                {plans.map((item) => (
                  <li key={item.id} className={listRow}>
                    <button
                      type="button"
                      onClick={() => setEditing({ section: 'plans', item })}
                      className="grid min-h-14 w-full cursor-pointer grid-cols-[minmax(0,1fr)_auto] items-center gap-x-4 gap-y-1 p-3.5 text-left md:grid-cols-[minmax(0,1.5fr)_minmax(0,1fr)_minmax(0,1fr)] md:px-6"
                    >
                      <span className="row-span-2 md:row-span-1">
                        <span className="block text-base font-semibold">{item.name}</span>
                        <span className="block text-sm text-muted-foreground">{item.classesPerWeek}x por semana</span>
                      </span>
                      <span className="col-start-2 row-start-1 text-right text-sm md:col-start-auto md:row-start-auto md:text-left md:text-base">
                        <span className="text-muted-foreground">Bateria </span>
                        {formatMoney(item.drumsPrice)}
                      </span>
                      <span className="col-start-2 row-start-2 text-right text-sm md:col-start-auto md:row-start-auto md:text-left md:text-base">
                        <span className="text-muted-foreground">Demais </span>
                        {formatMoney(item.standardPrice)}
                      </span>
                    </button>
                  </li>
                ))}
              </ul>
            </div>
          </TabsContent>
        </Tabs>
      )}
      {editing?.section === 'instruments' && (
        <InstrumentFormModal
          instrument={editing.item as InstrumentOption | null}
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
      {editing?.section === 'plans' && (
        <PlanFormModal
          plan={editing.item as PlanOption | null}
          onSubmit={(body: SavePlan) => save(() => gateway.savePlan(idOf(editing.item as PlanOption | null), body), 'Não foi possível salvar o plano.')}
          onDelete={() => save(() => gateway.removePlan((editing.item as PlanOption).id), 'Não foi possível excluir o plano.')}
          onClose={() => setEditing(null)}
        />
      )}
    </main>
  )
}
