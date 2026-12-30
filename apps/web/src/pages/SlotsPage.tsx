import { useCallback, useEffect, useMemo, useState } from 'react'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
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
      {!error && slots === null && <p className="text-muted-foreground">Carregando...</p>}
      {slots && (
        <>
          <div className="flex flex-wrap items-center gap-4">
            {activeRole === 'owner' && (
              <div className="min-w-56">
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
          {slots.length === 0 && <p className="text-muted-foreground">Nenhum horário cadastrado.</p>}
          {slots.length > 0 && visible.length === 0 && <p className="text-muted-foreground">Nenhum horário com esse filtro.</p>}
          {visible.length > 0 && (
            <div className="overflow-hidden rounded-2xl border-[1.5px] border-ink bg-surface">
              <div className="hidden grid-cols-[minmax(0,1.5fr)_minmax(0,1.5fr)_minmax(0,1.6fr)_minmax(0,1.8fr)_110px] gap-4 px-6 py-3.5 text-xs font-semibold tracking-wider text-muted-foreground uppercase md:grid">
                <span>Horário e sala</span>
                <span>Professor</span>
                <span>Tipo</span>
                <span>Alunos</span>
                <span>Situação</span>
              </div>
              <ul className="m-0 list-none p-0">
                {visible.map((slot) => {
                  const situation = SITUATION[situationOf(slot)]
                  return (
                    <li
                      key={slot.id}
                      className="flex flex-col gap-1 border-t border-ink/15 px-4 py-3 first:border-t-0 md:grid md:grid-cols-[minmax(0,1.5fr)_minmax(0,1.5fr)_minmax(0,1.6fr)_minmax(0,1.8fr)_110px] md:items-center md:gap-4 md:px-6 md:first:border-t"
                    >
                      <span>
                        <span className="block text-base font-semibold">{slotTitle(slot)}</span>
                        <span className="block text-sm text-muted-foreground">{slot.roomName}</span>
                      </span>
                      <span>{slot.teacherName}</span>
                      <span>{kindText(slot)}</span>
                      <span className="text-muted-foreground">{studentsText(slot)}</span>
                      <span>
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
