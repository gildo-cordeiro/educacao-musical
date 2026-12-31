import { CalendarOff, ChevronLeft, ChevronRight, Plus } from 'lucide-react'
import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import { useNavigate } from 'react-router'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { AgendaRows } from '../components/calendar/AgendaRows'
import { CalendarSidebar, type TeacherChoice } from '../components/calendar/CalendarSidebar'
import { EntryCard } from '../components/calendar/EntryCard'
import { MiniCalendar } from '../components/calendar/MiniCalendar'
import { MonthGrid } from '../components/calendar/MonthGrid'
import { TimeGrid } from '../components/calendar/TimeGrid'
import { Dialog, DialogContent, DialogDescription, DialogTitle } from '../components/ui/dialog'
import { Button } from '../components/ui/button'
import { Skeleton } from '../components/ui/skeleton'
import {
  buildEntries,
  dayHasClasses,
  monthDays,
  shiftView,
  splitPeriod,
  viewRange,
  viewTitle,
  weekdayOf,
  type CalendarEntry,
  type CalendarView,
  type Filters,
} from '../lib/calendar'
import { longDate, weekDays, type AttendanceRow, type Holiday, type Lesson } from '../lib/lessons'
import { todayIso } from '../lib/months'
import { useIsDesktop } from '../lib/useIsDesktop'
import { cn, fabClearance } from '../lib/utils'
import { CatalogGateway, type Room, type TeacherOption } from './catalogGateway'
import { HolidayModal } from './HolidayModal'
import { LeadResultModal } from './LeadResultModal'
import { LeadsGateway } from './leadsGateway'
import type { Lead } from '../lib/leads'
import { LessonRecordModal } from './LessonRecordModal'
import { DayList } from './LessonsDayList'
import { LessonsGateway, type LessonsOfPeriod, type MakeupRequest, type MoveRequest } from './lessonsGateway'
import { MakeupModal } from './MakeupModal'
import { MoveLessonModal } from './MoveLessonModal'
import { SlotFormModal } from './SlotFormModal'
import { SlotsGateway, type SaveSlot, type Slot } from './slotsGateway'

type Dialogs =
  | { kind: 'record'; lessonId: number }
  | { kind: 'makeup'; lessonId: number; studentId: number }
  | { kind: 'move'; lessonId: number }
  | { kind: 'holiday' }
  | { kind: 'trial'; lead: Lead }
  | { kind: 'slot'; slotId: number | null; prefill?: { weekday: number; startTime: string } }

const VIEWS: { view: CalendarView; label: string; mobile: boolean }[] = [
  { view: 'day', label: 'Dia', mobile: true },
  { view: 'week', label: 'Semana', mobile: true },
  { view: 'month', label: 'Mês', mobile: true },
  { view: 'list', label: 'Lista', mobile: false },
]

function failureText(failure: unknown, fallback: string): string {
  return failure instanceof ApiError ? failure.message : fallback
}

export function AgendaPage() {
  const { api, profile, activeRole, can } = useAuth()
  const navigate = useNavigate()
  const desktop = useIsDesktop()
  const isOwner = activeRole === 'owner'
  const ownTeacherId = isOwner ? null : (profile?.teacherId ?? null)
  const canSlots = can('slots_manage')
  const canEditSlot = useCallback((slot: Slot) => canSlots && (ownTeacherId === null || slot.teacherId === ownTeacherId), [canSlots, ownTeacherId])
  const lessonsApi = useMemo(() => new LessonsGateway(api), [api])
  const slotsApi = useMemo(() => new SlotsGateway(api), [api])
  const catalog = useMemo(() => new CatalogGateway(api), [api])
  const leadsApi = useMemo(() => new LeadsGateway(api), [api])
  const canTrialResult = can('trial_result')
  const canTrials = canTrialResult || can('leads_manage')
  const today = useMemo(() => todayIso(), [])
  const [view, setView] = useState<CalendarView>(() => (desktop ? 'week' : 'day'))
  const [date, setDate] = useState(today)
  const [data, setData] = useState<LessonsOfPeriod | null>(null)
  const [slots, setSlots] = useState<Slot[]>([])
  const [rooms, setRooms] = useState<Room[]>([])
  const [trials, setTrials] = useState<Lead[]>([])
  const [teachers, setTeachers] = useState<TeacherOption[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [dialog, setDialog] = useState<Dialogs | null>(null)
  const [selected, setSelected] = useState<CalendarEntry | null>(null)
  const [hiddenTeachers, setHiddenTeachers] = useState<ReadonlySet<number>>(new Set())
  const [showFree, setShowFree] = useState(true)
  const [showInactive, setShowInactive] = useState(false)
  const latest = useRef(0)

  const { from, to } = useMemo(() => viewRange(view, date), [view, date])

  const load = useCallback(async () => {
    const request = ++latest.current
    setError(null)
    setLoading(true)
    try {
      const [periods, slotList, roomList, teacherList, trialList] = await Promise.all([
        Promise.all(splitPeriod(from, to).map((part) => lessonsApi.list(part.from, part.to))),
        slotsApi.list(),
        catalog.rooms(),
        isOwner ? catalog.teachers() : Promise.resolve([]),
        canTrials ? leadsApi.list().catch(() => [] as Lead[]) : Promise.resolve([] as Lead[]),
      ])
      if (request !== latest.current) return
      setData({ lessons: periods.flatMap((period) => period.lessons), holidays: periods.flatMap((period) => period.holidays) })
      setSlots(slotList)
      setTrials(trialList)
      setRooms(roomList)
      setTeachers(teacherList)
    } catch (failure) {
      if (request === latest.current) setError(failureText(failure, 'Não foi possível carregar as aulas.'))
    } finally {
      if (request === latest.current) setLoading(false)
    }
  }, [lessonsApi, slotsApi, catalog, leadsApi, canTrials, from, to, isOwner])

  useEffect(() => {
    if (profile) void load()
  }, [profile, load])

  const lessons = useMemo(() => data?.lessons ?? [], [data])
  const holidays = useMemo(() => new Map<string, Holiday>((data?.holidays ?? []).map((holiday) => [holiday.date, holiday])), [data])
  const filters = useMemo<Filters>(() => ({ showFree, showInactive: isOwner && showInactive, hiddenTeachers }), [showFree, showInactive, isOwner, hiddenTeachers])
  const lessonFilters = useMemo<Filters>(() => ({ ...filters, showFree: false, showInactive: false }), [filters])
  const entriesFor = useCallback((day: string) => buildEntries(day, lessons, slots, holidays, today, filters, trials), [lessons, slots, holidays, today, filters, trials])
  const lessonEntriesFor = useCallback((day: string) => buildEntries(day, lessons, slots, holidays, today, lessonFilters, trials), [lessons, slots, holidays, today, lessonFilters, trials])

  const teacherChoices = useMemo<TeacherChoice[]>(() => {
    const byId = new Map<number, string>()
    for (const slot of slots) byId.set(slot.teacherId, slot.teacherName)
    for (const lesson of lessons) byId.set(lesson.teacherId, lesson.teacherName)
    return [...byId.entries()].map(([id, name]) => ({ id, name })).sort((a, b) => a.name.localeCompare(b.name, 'pt-BR'))
  }, [slots, lessons])

  function toggleTeacher(id: number) {
    setHiddenTeachers((current) => {
      const next = new Set(current)
      if (next.has(id)) next.delete(id)
      else next.add(id)
      return next
    })
  }

  function openDay(day: string) {
    setDate(day)
    setView('day')
  }

  function closeCard() {
    setSelected(null)
  }

  async function act(action: () => Promise<unknown>, fallback: string): Promise<string | null> {
    try {
      await action()
    } catch (failure) {
      return failureText(failure, fallback)
    }
    await load()
    return null
  }

  const lessonOf = (id: number): Lesson | undefined => lessons.find((lesson) => lesson.id === id)
  const current = dialog && (dialog.kind === 'record' || dialog.kind === 'makeup' || dialog.kind === 'move') ? lessonOf(dialog.lessonId) : undefined
  const makeupRow = dialog?.kind === 'makeup' ? current?.attendance.find((row) => row.studentId === dialog.studentId) : undefined
  const slotInDialog = dialog?.kind === 'slot' && dialog.slotId !== null ? slots.find((slot) => slot.id === dialog.slotId) : undefined

  function openRecord(lesson: Lesson) {
    closeCard()
    setDialog({ kind: 'record', lessonId: lesson.id })
  }

  function openMakeup(lesson: Lesson, row: AttendanceRow) {
    closeCard()
    setDialog({ kind: 'makeup', lessonId: lesson.id, studentId: row.studentId })
  }

  function openMove(lesson: Lesson) {
    closeCard()
    setDialog({ kind: 'move', lessonId: lesson.id })
  }

  async function undoMove(lesson: Lesson) {
    const failure = await act(() => lessonsApi.undoMove(lesson.id), 'Não foi possível desfazer.')
    if (!failure) closeCard()
    return failure
  }

  function openSlot(slot: Slot) {
    closeCard()
    setDialog({ kind: 'slot', slotId: slot.id })
  }

  async function cancelLesson(lesson: Lesson, cancelled: boolean) {
    const failure = await act(() => lessonsApi.setCancelled(lesson.id, cancelled), 'Não foi possível mudar a aula.')
    if (!failure) closeCard()
    return failure
  }

  function openTrialResult(lead: Lead) {
    closeCard()
    setDialog({ kind: 'trial', lead })
  }

  function openLeads() {
    closeCard()
    navigate('/interessados')
  }

  function enroll(slot: Slot) {
    closeCard()
    navigate(`/matriculas?novo=${slot.id}&professor=${slot.teacherId}`)
  }

  async function saveSlot(id: number | null, request: SaveSlot) {
    const failure = await act(() => slotsApi.save(id, request), 'Não foi possível salvar o horário.')
    if (!failure) setDialog(null)
    return failure
  }

  async function deleteSlot(id: number) {
    const failure = await act(() => slotsApi.remove(id), 'Não foi possível excluir o horário.')
    if (!failure) setDialog(null)
    return failure
  }

  async function saveMakeup(lesson: Lesson, request: MakeupRequest) {
    const failure = await act(() => lessonsApi.scheduleMakeup(lesson.id, request), 'Não foi possível agendar a reposição.')
    if (!failure) setDialog({ kind: 'record', lessonId: lesson.id })
    return failure
  }

  const renderCard = (entry: CalendarEntry) => (
    <EntryCard
      entry={entry}
      today={today}
      isOwner={isOwner}
      canRecord={can('attendance_record')}
      canMakeup={can('makeup_schedule')}
      canMove={can('lessons_move_own')}
      canMoveOthers={can('lessons_move_others')}
      canCancel={can('lessons_cancel')}
      ownTeacherId={ownTeacherId}
      canEditSlot={canEditSlot}
      onRegister={openRecord}
      onMakeup={openMakeup}
      onCancelLesson={cancelLesson}
      onMove={openMove}
      onUndoMove={undoMove}
      onEditSlot={openSlot}
      onEnroll={enroll}
      canTrialResult={canTrialResult}
      onTrialResult={openTrialResult}
      onOpenLeads={openLeads}
    />
  )

  const days = useMemo(() => (view === 'week' ? weekDays(date) : view === 'month' ? monthDays(date) : [date]), [view, date])
  const holidayOfDate = holidays.get(date)
  const holidayButton = isOwner ? (
    <Button variant="secondary" size="sm" onClick={() => setDialog({ kind: 'holiday' })}>
      <CalendarOff aria-hidden="true" />
      {holidayOfDate ? 'Ver feriado' : 'Marcar feriado'}
    </Button>
  ) : undefined
  const openNew = (day?: string, time?: string) =>
    setDialog({ kind: 'slot', slotId: null, prefill: day && time ? { weekday: weekdayOf(day), startTime: time } : undefined })
  const listLessons = lessons.filter((lesson) => lesson.date === date && !hiddenTeachers.has(lesson.teacherId))

  const gridProps = { holidays, today, selectedKey: selected?.key ?? null, desktop, onSelect: setSelected, renderCard }

  return (
    <main className={cn('flex flex-col gap-5 px-5 md:px-0', fabClearance)}>
      <h1 className="m-0 font-display text-4xl font-medium tracking-tight md:text-5xl">Aulas e agenda</h1>
      <div className="flex flex-wrap items-center gap-2 md:gap-3">
        <Button variant="secondary" onClick={() => setDate(today)}>
          Hoje
        </Button>
        <Button variant="secondary" size="icon" aria-label="Período anterior" onClick={() => setDate((value) => shiftView(view, value, -1))}>
          <ChevronLeft aria-hidden="true" />
        </Button>
        <Button variant="secondary" size="icon" aria-label="Próximo período" onClick={() => setDate((value) => shiftView(view, value, 1))}>
          <ChevronRight aria-hidden="true" />
        </Button>
        <h2 aria-live="polite" className="m-0 min-w-0 flex-1 font-display text-xl font-medium tracking-tight whitespace-nowrap md:flex-none md:px-2 md:text-2xl">
          {viewTitle(view, date)}
        </h2>
        <div className="flex w-full gap-2 md:ml-auto md:w-auto" role="group" aria-label="Visão">
          {VIEWS.map((item) => (
            <Button
              key={item.view}
              variant="secondary"
              aria-pressed={view === item.view}
              className={cn('flex-1 rounded-full px-4 font-medium aria-pressed:bg-primary md:flex-none', !item.mobile && 'hidden md:inline-flex')}
              onClick={() => setView(item.view)}
            >
              {item.label}
            </Button>
          ))}
        </div>
        {canSlots && (
          <Button className="hidden md:inline-flex" onClick={() => openNew()}>
            <Plus aria-hidden="true" />
            Novo horário
          </Button>
        )}
      </div>

      {error && (
        <div role="alert" className="flex flex-wrap items-center gap-3 text-danger">
          {error}
          <Button variant="secondary" onClick={() => void load()}>
            Tentar de novo
          </Button>
        </div>
      )}
      {!error && data === null && <CalendarSkeleton />}
      {data && (
        <div className="grid items-start gap-5 lg:grid-cols-[248px_minmax(0,1fr)]">
          <CalendarSidebar
            date={date}
            today={today}
            highlightWeek={view === 'week'}
            hasClasses={(day) => dayHasClasses(day, slots)}
            onPick={setDate}
            teachers={teacherChoices}
            hiddenTeachers={hiddenTeachers}
            onToggleTeacher={toggleTeacher}
            showFree={showFree}
            onShowFree={setShowFree}
            showInactive={showInactive}
            onShowInactive={setShowInactive}
            isOwner={isOwner}
            canFilterTeachers={can('agenda_view_others')}
          />
          <div className={cn('flex min-w-0 flex-col gap-4 transition-opacity duration-200', loading && 'opacity-60')}>
            {view === 'week' && desktop && (
              <TimeGrid {...gridProps} days={days} entriesFor={entriesFor} onOpenDay={openDay} onEmptyClick={canSlots ? openNew : undefined} />
            )}
            {view === 'day' && (
              <TimeGrid {...gridProps} days={days} entriesFor={entriesFor} onEmptyClick={canSlots ? openNew : undefined} dayAction={holidayButton} />
            )}
            {view === 'week' && !desktop && (
              <ul className="m-0 flex list-none flex-col gap-4 p-0">
                {days.map((day) => (
                  <li key={day}>
                    <h3 className="m-0 mb-2 text-sm font-semibold">
                      {longDate(day)}
                      {holidays.has(day) ? ' · Feriado' : ''}
                    </h3>
                    <AgendaRows entries={entriesFor(day)} today={today} selectedKey={selected?.key ?? null} onSelect={setSelected} renderCard={renderCard} />
                  </li>
                ))}
              </ul>
            )}
            {view === 'month' && desktop && <MonthGrid {...gridProps} days={days} month={date} entriesFor={lessonEntriesFor} onOpenDay={openDay} />}
            {view === 'month' && !desktop && (
              <>
                <MiniCalendar large date={date} today={today} highlightWeek={false} hasClasses={(day) => dayHasClasses(day, slots)} onPick={setDate} />
                <h3 className="m-0 text-sm font-semibold">{longDate(date)}</h3>
                <AgendaRows
                  entries={entriesFor(date)}
                  today={today}
                  selectedKey={selected?.key ?? null}
                  onSelect={setSelected}
                  renderCard={renderCard}
                />
              </>
            )}
            {view === 'list' && (
              <>
                {holidayButton && <div className="flex justify-end">{holidayButton}</div>}
                <DayList
                  lessons={listLessons}
                  holiday={holidayOfDate}
                  today={today}
                  onOpen={openRecord}
                  onMakeup={openMakeup}
                  canRecord={can('attendance_record')}
                  canMakeup={can('makeup_schedule')}
                  ownTeacherId={ownTeacherId}
                />
              </>
            )}
          </div>
        </div>
      )}

      {canSlots && (
        <Button size="icon-lg" aria-label="Novo horário" className="fixed right-5 bottom-24 z-10 size-14 rounded-full shadow-lg md:hidden" onClick={() => openNew()}>
          <Plus aria-hidden="true" />
        </Button>
      )}

      {!desktop && selected && (
        <Dialog open onOpenChange={(open) => !open && closeCard()}>
          <DialogContent>
            <DialogTitle className="sr-only">Detalhes</DialogTitle>
            <DialogDescription className="sr-only">Detalhes da aula ou do horário</DialogDescription>
            {renderCard(selected)}
          </DialogContent>
        </Dialog>
      )}

      {dialog?.kind === 'trial' && (
        <LeadResultModal
          lead={dialog.lead}
          onSubmit={async (status) => {
            const failure = await act(() => leadsApi.setStatus(dialog.lead.id, status), 'Não foi possível registrar o resultado.')
            if (!failure) setDialog(null)
            return failure
          }}
          onClose={() => setDialog(null)}
        />
      )}
      {dialog?.kind === 'holiday' && (
        <HolidayModal
          date={date}
          holiday={holidayOfDate}
          onSave={async (name) => {
            const failure = await act(() => lessonsApi.saveHoliday(date, name), 'Não foi possível marcar o feriado.')
            if (!failure) setDialog(null)
            return failure
          }}
          onRemove={async () => {
            const failure = await act(() => lessonsApi.deleteHoliday(date), 'Não foi possível desmarcar o feriado.')
            if (!failure) setDialog(null)
            return failure
          }}
          onClose={() => setDialog(null)}
        />
      )}
      {dialog?.kind === 'record' && current && (
        <LessonRecordModal
          key={current.id}
          lesson={current}
          holiday={holidays.get(current.date)}
          today={today}
          isOwner={isOwner}
          canCancel={can('lessons_cancel') && (ownTeacherId === null || current.teacherId === ownTeacherId)}
          canMakeup={can('makeup_schedule')}
          onSave={async (report, attendance) => {
            const failure = await act(() => lessonsApi.saveRecord(current.id, report, attendance), 'Não foi possível salvar o registro.')
            if (!failure) setDialog(null)
            return failure
          }}
          onCancelLesson={(cancelled) => act(() => lessonsApi.setCancelled(current.id, cancelled), 'Não foi possível mudar a aula.')}
          onMakeup={(row) => setDialog({ kind: 'makeup', lessonId: current.id, studentId: row.studentId })}
          onUnmakeup={(row) => act(() => lessonsApi.unscheduleMakeup(current.id, row.studentId), 'Não foi possível desmarcar a reposição.')}
          onClose={() => setDialog(null)}
        />
      )}
      {current && makeupRow && (
        <MakeupModal
          lesson={current}
          row={makeupRow}
          rooms={rooms}
          onSubmit={(request) => saveMakeup(current, request)}
          onClose={() => setDialog({ kind: 'record', lessonId: current.id })}
        />
      )}
      {dialog?.kind === 'move' && current && (
        <MoveLessonModal
          lesson={current}
          rooms={rooms}
          onSubmit={async (request: MoveRequest) => {
            const failure = await act(() => lessonsApi.move(current.id, request), 'Não foi possível mover a aula.')
            if (!failure) setDialog(null)
            return failure
          }}
          onClose={() => setDialog(null)}
        />
      )}
      {dialog?.kind === 'slot' && canSlots && (dialog.slotId === null || (slotInDialog && canEditSlot(slotInDialog))) && (
        <SlotFormModal
          key={dialog.slotId ?? 'new'}
          slot={slotInDialog ?? null}
          prefill={dialog.prefill}
          teachers={teachers}
          fixedTeacherId={ownTeacherId ?? undefined}
          rooms={rooms}
          today={today}
          onSave={(request) => saveSlot(slotInDialog?.id ?? null, request)}
          onDelete={() => (slotInDialog ? deleteSlot(slotInDialog.id) : Promise.resolve(null))}
          onClose={() => setDialog(null)}
        />
      )}
    </main>
  )
}

function CalendarSkeleton() {
  return (
    <div role="status" aria-label="Carregando" className="grid items-start gap-5 lg:grid-cols-[248px_minmax(0,1fr)]">
      <div className="hidden flex-col gap-3.5 lg:flex">
        <Skeleton className="h-60 rounded-2xl bg-ink/10" />
        <Skeleton className="h-36 rounded-2xl bg-ink/10" />
      </div>
      <div className="overflow-hidden rounded-2xl border border-line bg-surface shadow-card">
        <div className="flex gap-4 border-b border-line p-4">
          {Array.from({ length: 7 }, (_, index) => (
            <Skeleton key={index} className="h-9 flex-1 bg-ink/10" />
          ))}
        </div>
        <div className="flex flex-col gap-3 p-4">
          {Array.from({ length: 5 }, (_, index) => (
            <Skeleton key={index} className={cn('h-12 bg-ink/10', index % 2 ? 'w-2/3' : 'w-5/6')} />
          ))}
        </div>
      </div>
    </div>
  )
}
