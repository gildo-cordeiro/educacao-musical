import { Clock } from 'lucide-react'
import { useCallback, useEffect, useMemo, useState } from 'react'
import { EmptyState } from '../components/EmptyState'
import { ListSkeleton } from '../components/LoadingSkeletons'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { listBox, listItems, listRow } from '../lib/utils'
import { Badge } from '../components/ui/badge'
import { Checkbox } from '../components/ui/checkbox'
import { Label } from '../components/ui/label'
import { NativeSelect } from '../components/ui/native-select'
import { filterSlots, kindText, situationOf, slotTitle, SlotsGateway, studentsText, type Slot, type SlotSituation } from './slotsGateway'

const SITUATION: Record<SlotSituation, { label: string; variant: 'success' | 'warning' | 'neutral' }> = {
  free: { label: 'Livre', variant: 'success' },
  full: { label: 'Cheio', variant: 'warning' },
  inactive: { label: 'Desativado', variant: 'neutral' },
}

export function SlotsPage() {
  const { api, profile, activeRole } = useAuth()
  const gateway = useMemo(() => new SlotsGateway(api), [api])
  const [slots, setSlots] = useState<Slot[] | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [teacherId, setTeacherId] = useState<number | null>(null)
  const [showInactive, setShowInactive] = useState(false)

  const load = useCallback(async () => {
    setError(null)
    try {
      setSlots(await gateway.list())
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : 'Não foi possível carregar os horários.')
    }
  }, [gateway])

  useEffect(() => {
    if (profile) void load()
  }, [profile, load])

  const teachers = useMemo(() => {
    const byId = new Map<number, string>()
    for (const slot of slots ?? []) byId.set(slot.teacherId, slot.teacherName)
    return [...byId.entries()].map(([id, name]) => ({ id, name })).sort((a, b) => a.name.localeCompare(b.name, 'pt-BR'))
  }, [slots])
  const visible = useMemo(() => filterSlots(slots ?? [], teacherId, showInactive), [slots, teacherId, showInactive])

  return (
    <main className="flex flex-col gap-6 px-5 md:px-0">
      <h1 className="m-0 font-display text-4xl font-medium tracking-tight md:text-5xl">Horários</h1>
      {error && (
        <p role="alert" className="text-danger">
          {error}
        </p>
      )}
      {!error && slots === null && <ListSkeleton />}
      {slots && (
        <>
          <div className="flex flex-wrap items-center gap-4">
            {activeRole === 'owner' && (
              <div className="w-64">
                <NativeSelect
                  aria-label="Professor"
                  value={teacherId ?? ''}
                  onChange={(event) => setTeacherId(event.target.value === '' ? null : Number(event.target.value))}
                >
                  <option value="">Todos os professores</option>
                  {teachers.map((teacher) => (
                    <option key={teacher.id} value={teacher.id}>
                      {teacher.name}
                    </option>
                  ))}
                </NativeSelect>
              </div>
            )}
            <Label className="min-h-11 flex-row items-center gap-2 text-[15px] font-normal">
              <Checkbox checked={showInactive} onCheckedChange={(checked) => setShowInactive(checked === true)} />
              Mostrar desativados
            </Label>
          </div>
          {slots.length === 0 && (
          <EmptyState
            icon={Clock}
            title="Nenhum horário cadastrado"
            hint="Os horários semanais aparecem aqui quando forem criados na matrícula."
          />
        )}
          {slots.length > 0 && visible.length === 0 && (
          <EmptyState
            icon={Clock}
            title="Nenhum horário com esse filtro"
            hint="Mude o professor ou mostre os desativados."
            action={{ label: 'Limpar filtro', secondary: true, onClick: () => { setTeacherId(null); setShowInactive(false) } }}
          />
        )}
          {visible.length > 0 && (
            <div className={listBox}>
              <div className="hidden grid-cols-[minmax(0,1.5fr)_minmax(0,1.5fr)_minmax(0,1.6fr)_minmax(0,1.8fr)_110px] gap-4 px-6 py-3.5 text-xs font-semibold tracking-wider text-muted-foreground uppercase md:grid">
                <span>Horário e sala</span>
                <span>Professor</span>
                <span>Tipo</span>
                <span>Alunos</span>
                <span>Situação</span>
              </div>
              <ul className={listItems}>
                {visible.map((slot) => {
                  const situation = SITUATION[situationOf(slot)]
                  return (
                    <li
                      key={slot.id}
                      className={`grid grid-cols-[minmax(0,1fr)_auto] gap-x-2 gap-y-1 p-3.5 md:grid-cols-[minmax(0,1.5fr)_minmax(0,1.5fr)_minmax(0,1.6fr)_minmax(0,1.8fr)_110px] md:items-center md:gap-4 md:px-6 md:py-3 ${listRow}`}
                    >
                      <span>
                        <span className="block text-base font-semibold">{slotTitle(slot)}</span>
                        <span className="block text-sm text-muted-foreground">{slot.roomName}</span>
                      </span>
                      <span className="col-span-2 row-start-2 text-[13px] text-muted-foreground md:col-span-1 md:row-start-auto md:text-base md:text-foreground">
                        {slot.teacherName}
                        <span className="md:hidden"> · {kindText(slot)}</span>
                      </span>
                      <span className="hidden md:inline">{kindText(slot)}</span>
                      <span className="col-span-2 row-start-3 text-[13px] text-muted-foreground md:col-span-1 md:row-start-auto md:text-base">{studentsText(slot)}</span>
                      <span className="col-start-2 row-start-1 md:col-start-auto md:row-start-auto">
                        <Badge variant={situation.variant}>{situation.label}</Badge>
                      </span>
                    </li>
                  )
                })}
              </ul>
            </div>
          )}
        </>
      )}
    </main>
  )
}
