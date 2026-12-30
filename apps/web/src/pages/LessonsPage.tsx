import { CalendarDays, CalendarOff } from 'lucide-react'
import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { Icon } from '../components/Icon'
import { EmptyState } from '../components/EmptyState'
import { ListSkeleton } from '../components/LoadingSkeletons'
import { Badge } from '../components/ui/badge'
import { Button } from '../components/ui/button'
import { NativeSelect } from '../components/ui/native-select'
import {
  addDays,
  dayLabel,
  longDate,
  lessonSituation,
  pendingMakeups,
  shortDay,
  studentsLabel,
  timeRange,
  timeText,
  weekDays,
  weekTitle,
  type AttendanceRow,
  type Holiday,
  type Lesson,
} from '../lib/lessons'
import { todayIso } from '../lib/months'
import { listBox, listItems, listRow } from '../lib/utils'
import { CatalogGateway } from './catalogGateway'
import { HolidayModal } from './HolidayModal'
import { LessonRecordModal } from './LessonRecordModal'
import { LessonsGateway, type LessonsOfPeriod, type MakeupRequest } from './lessonsGateway'
import { MakeupModal } from './MakeupModal'

type View = 'day' | 'week'
type Filter = 'teacher' | 'room'

type Dialog =
  | { kind: 'record'; lessonId: number }
  | { kind: 'makeup'; lessonId: number; studentId: number }
  | { kind: 'holiday' }

function failureText(failure: unknown, fallback: string): string {
  return failure instanceof ApiError ? failure.message : fallback
}

export function LessonsPage() {
  const { api, profile, activeRole } = useAuth()
  const isOwner = activeRole === 'owner'
  const gateway = useMemo(() => new LessonsGateway(api), [api])
  const catalog = useMemo(() => new CatalogGateway(api), [api])
  const today = useMemo(() => todayIso(), [])
  const [view, setView] = useState<View>('day')
  const [date, setDate] = useState(today)
  const [data, setData] = useState<LessonsOfPeriod | null>(null)
  const [rooms, setRooms] = useState<{ id: number; name: string }[]>([])
  const [error, setError] = useState<string | null>(null)
  const [dialog, setDialog] = useState<Dialog | null>(null)
  const [filter, setFilter] = useState<Filter>('teacher')
  const [filterId, setFilterId] = useState<number | null>(null)

  const days = useMemo(() => (view === 'day' ? [date] : weekDays(date)), [view, date])
  const from = days[0] ?? date
  const to = days[days.length - 1] ?? date

  const latest = useRef(0)

  const load = useCallback(async () => {
    const request = ++latest.current
    setError(null)
    try {
      const [period, roomList] = await Promise.all([gateway.list(from, to), catalog.rooms()])
      if (request !== latest.current) return
      setData(period)
      setRooms(roomList)
    } catch (failure) {
      if (request === latest.current) setError(failureText(failure, 'Não foi possível carregar as aulas.'))
    }
  }, [gateway, catalog, from, to])

  useEffect(() => {
    if (profile) {
      setData(null)
      void load()
    }
  }, [profile, load])

  const holidays = useMemo(() => new Map((data?.holidays ?? []).map((holiday) => [holiday.date, holiday])), [data])
  const lessons = data?.lessons ?? []

  const options = useMemo(() => {
    const byId = new Map<number, string>()
    for (const lesson of lessons) {
      if (filter === 'teacher') byId.set(lesson.teacherId, lesson.teacherName)
      else byId.set(lesson.roomId, lesson.roomName)
    }
    return [...byId.entries()].map(([id, name]) => ({ id, name })).sort((a, b) => a.name.localeCompare(b.name, 'pt-BR'))
  }, [lessons, filter])

  const shown = useMemo(() => {
    if (view === 'day' || !isOwner || filterId === null) return lessons
    return lessons.filter((lesson) => (filter === 'teacher' ? lesson.teacherId : lesson.roomId) === filterId)
  }, [lessons, view, isOwner, filter, filterId])

  function move(direction: number) {
    setDate((current) => addDays(current, direction * (view === 'day' ? 1 : 7)))
  }

  async function act(action: () => Promise<void>, fallback: string): Promise<string | null> {
    try {
      await action()
    } catch (failure) {
      return failureText(failure, fallback)
    }
    await load()
    return null
  }

  const lessonOf = (id: number) => lessons.find((lesson) => lesson.id === id)

  async function saveRecord(lesson: Lesson, report: string | null, attendance: Parameters<LessonsGateway['saveRecord']>[2]) {
    return act(() => gateway.saveRecord(lesson.id, report, attendance), 'Não foi possível salvar o registro.')
  }

  async function saveMakeup(lesson: Lesson, request: MakeupRequest) {
    const failure = await act(() => gateway.scheduleMakeup(lesson.id, request), 'Não foi possível agendar a reposição.')
    if (!failure) setDialog({ kind: 'record', lessonId: lesson.id })
    return failure
  }

  const current = dialog && dialog.kind !== 'holiday' ? lessonOf(dialog.lessonId) : undefined
  const makeupRow = dialog?.kind === 'makeup' ? current?.attendance.find((row) => row.studentId === dialog.studentId) : undefined
  const heading = view === 'day' ? 'Aulas do dia' : 'Agenda da semana'
  const title = view === 'day' ? longDate(date) : weekTitle(date)
  const hint = view === 'day' ? dayLabel(date, today) : ''

  return (
    <main className="flex flex-col gap-6 px-5 md:px-0">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <h1 className="m-0 font-display text-4xl font-medium tracking-tight md:text-5xl">{heading}</h1>
        {isOwner && view === 'day' && (
          <Button variant="secondary" onClick={() => setDialog({ kind: 'holiday' })}>
            {holidays.has(date) ? 'Ver feriado' : 'Marcar feriado'}
          </Button>
        )}
      </div>
      <div className="flex flex-wrap items-center gap-3">
        <nav className="inline-flex items-center gap-1 rounded-[14px] border border-line shadow-card bg-surface p-1" aria-label="Período">
          <Button variant="ghost" size="icon" aria-label={view === 'day' ? 'Dia anterior' : 'Semana anterior'} onClick={() => move(-1)}>
            <Icon name="previous" />
          </Button>
          <span className="min-w-40 px-1 text-center text-sm font-semibold md:min-w-64">
            {title}
            {hint && <span className="block text-xs font-normal text-muted-foreground">{hint}</span>}
          </span>
          <Button variant="ghost" size="icon" aria-label={view === 'day' ? 'Próximo dia' : 'Próxima semana'} onClick={() => move(1)}>
            <Icon name="next" />
          </Button>
        </nav>
        {date !== today && (
          <Button variant="ghost" onClick={() => setDate(today)}>
            Voltar para hoje
          </Button>
        )}
        <div className="flex gap-2 md:ml-auto" role="group" aria-label="Visão">
          {(['day', 'week'] as const).map((item) => (
            <Button
              key={item}
              variant="secondary"
              aria-pressed={view === item}
              className="rounded-full px-4 font-medium aria-pressed:bg-primary"
              onClick={() => setView(item)}
            >
              {item === 'day' ? 'Dia' : 'Semana'}
            </Button>
          ))}
        </div>
      </div>
      {view === 'week' && isOwner && (
        <div className="flex flex-wrap items-center gap-3">
          {(['teacher', 'room'] as const).map((item) => (
            <Button
              key={item}
              variant="secondary"
              aria-pressed={filter === item}
              className="rounded-full px-4 font-medium aria-pressed:bg-primary"
              onClick={() => {
                setFilter(item)
                setFilterId(null)
              }}
            >
              {item === 'teacher' ? 'Professor' : 'Sala'}
            </Button>
          ))}
          <div className="w-60">
            <NativeSelect
              aria-label={filter === 'teacher' ? 'Professor' : 'Sala'}
              value={filterId ?? ''}
              onChange={(event) => setFilterId(event.target.value === '' ? null : Number(event.target.value))}
            >
              <option value="">{filter === 'teacher' ? 'Todos os professores' : 'Todas as salas'}</option>
              {options.map((option) => (
                <option key={option.id} value={option.id}>
                  {option.name}
                </option>
              ))}
            </NativeSelect>
          </div>
        </div>
      )}
      {error && (
        <div role="alert" className="flex flex-wrap items-center gap-3 text-danger">
          {error}
          <Button variant="secondary" onClick={() => void load()}>
            Tentar de novo
          </Button>
        </div>
      )}
      {!error && data === null && <ListSkeleton />}
      {data && view === 'day' && (
        <DayList
          date={date}
          lessons={shown}
          holiday={holidays.get(date)}
          today={today}
          onOpen={(lesson) => setDialog({ kind: 'record', lessonId: lesson.id })}
          onMakeup={(lesson, row) => setDialog({ kind: 'makeup', lessonId: lesson.id, studentId: row.studentId })}
        />
      )}
      {data && view === 'week' && (
        <WeekView
          days={days}
          lessons={shown}
          holidays={holidays}
          today={today}
          onOpen={(lesson) => setDialog({ kind: 'record', lessonId: lesson.id })}
        />
      )}
      {dialog?.kind === 'holiday' && (
        <HolidayModal
          date={date}
          holiday={holidays.get(date)}
          onSave={async (name) => {
            const failure = await act(() => gateway.saveHoliday(date, name), 'Não foi possível marcar o feriado.')
            if (!failure) setDialog(null)
            return failure
          }}
          onRemove={async () => {
            const failure = await act(() => gateway.deleteHoliday(date), 'Não foi possível desmarcar o feriado.')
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
          onSave={async (report, attendance) => {
            const failure = await saveRecord(current, report, attendance)
            if (!failure) setDialog(null)
            return failure
          }}
          onCancelLesson={(cancelled) => act(() => gateway.setCancelled(current.id, cancelled), 'Não foi possível mudar a aula.')}
          onMakeup={(row) => setDialog({ kind: 'makeup', lessonId: current.id, studentId: row.studentId })}
          onUnmakeup={(row) => act(() => gateway.unscheduleMakeup(current.id, row.studentId), 'Não foi possível desmarcar a reposição.')}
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
    </main>
  )
}

interface DayListProps {
  date: string
  lessons: Lesson[]
  holiday: Holiday | undefined
  today: string
  onOpen: (lesson: Lesson) => void
  onMakeup: (lesson: Lesson, row: AttendanceRow) => void
}

function DayList({ lessons, holiday, today, onOpen, onMakeup }: DayListProps) {
  return (
    <>
      {holiday && (
        <p role="status" className="m-0 flex items-center gap-2 rounded-xl border border-line shadow-card bg-surface p-3 font-semibold">
          <CalendarOff size={18} aria-hidden="true" />
          Feriado{holiday.name ? `: ${holiday.name}` : ''}
        </p>
      )}
      {lessons.length === 0 && (
        <EmptyState
          icon={holiday ? CalendarOff : CalendarDays}
          title={holiday ? 'Dia de feriado' : 'Nenhuma aula neste dia'}
          hint={holiday ? 'Não há aulas nem presença neste dia.' : 'As aulas aparecem aqui conforme os horários e as matrículas.'}
        />
      )}
      {lessons.length > 0 && (
        <div className={listBox}>
          <ul className={listItems}>
            {lessons.map((lesson) => {
              const situation = lessonSituation(lesson, today)
              const pending = pendingMakeups(lesson)[0]
              return (
                <li
                  key={lesson.id}
                  className={`grid grid-cols-[minmax(0,1fr)_auto] gap-x-3 gap-y-2 p-3.5 md:grid-cols-[96px_minmax(0,1fr)_auto_auto] md:items-center md:gap-4 md:px-6 md:py-3.5 ${listRow}`}
                >
                  <span className="text-base font-bold md:row-span-1">
                    {timeText(lesson.startTime)}
                    <span className="hidden text-[13px] font-semibold text-muted-foreground md:block">{lesson.durationMin} min</span>
                  </span>
                  <span className="col-start-2 row-start-1 justify-self-end md:col-start-3 md:row-start-1">
                    <Badge variant={situation.variant}>{situation.label}</Badge>
                  </span>
                  <span className="col-span-2 row-start-2 min-w-0 md:col-span-1 md:col-start-2 md:row-start-1">
                    <span className="block text-base font-semibold">{studentsLabel(lesson)}</span>
                    <span className="block text-[13px] text-muted-foreground">
                      {lesson.makeupForDate ? 'Reposição · ' : ''}
                      {lesson.roomName} · {lesson.teacherName}
                    </span>
                  </span>
                  <span className="col-span-2 row-start-3 md:col-span-1 md:col-start-4 md:row-start-1">
                    {pending ? (
                      <Button onClick={() => onMakeup(lesson, pending)}>Agendar reposição</Button>
                    ) : (
                      <Button variant={situation.label === 'A registrar' ? 'default' : 'secondary'} onClick={() => onOpen(lesson)}>
                        Registrar
                      </Button>
                    )}
                  </span>
                </li>
              )
            })}
          </ul>
        </div>
      )}
    </>
  )
}

interface WeekViewProps {
  days: string[]
  lessons: Lesson[]
  holidays: Map<string, Holiday>
  today: string
  onOpen: (lesson: Lesson) => void
}

function WeekView({ days, lessons, holidays, today, onOpen }: WeekViewProps) {
  const times = [...new Set(lessons.map((lesson) => timeText(lesson.startTime)))].sort()
  const visibleDays = days.filter((day, index) => index < 6 || lessons.some((lesson) => lesson.date === day))
  if (lessons.length === 0) return <EmptyState icon={CalendarDays} title="Nenhuma aula nesta semana" hint="Veja outra semana nas setas ou limpe o filtro." />
  return (
    <>
      <div className="hidden overflow-hidden rounded-2xl border border-line shadow-card bg-surface md:block">
        <div className="grid text-[13px]" style={{ gridTemplateColumns: `64px repeat(${visibleDays.length}, minmax(0, 1fr))` }}>
          <span className="bg-ink/5 p-2" />
          {visibleDays.map((day) => (
            <span key={day} className="border-l border-line bg-ink/5 p-2 font-semibold">
              {shortDay(day)}
              {holidays.has(day) && <span className="ml-1 font-normal text-muted-foreground">· Feriado</span>}
              {day === today && <span className="ml-1 font-normal text-muted-foreground">· Hoje</span>}
            </span>
          ))}
          {times.map((time) => (
            <WeekRow key={time} time={time} days={visibleDays} lessons={lessons} holidays={holidays} onOpen={onOpen} />
          ))}
        </div>
      </div>
      <ul className="m-0 flex list-none flex-col gap-4 p-0 md:hidden">
        {visibleDays.map((day) => {
          const ofDay = lessons.filter((lesson) => lesson.date === day)
          return (
            <li key={day}>
              <h2 className="m-0 mb-2 text-sm font-semibold">
                {shortDay(day)}
                {holidays.has(day) ? ' · Feriado' : ''}
              </h2>
              {ofDay.length === 0 && <p className="m-0 text-[13px] text-muted-foreground">Sem aulas.</p>}
              <ul className="m-0 flex list-none flex-col gap-2 p-0">
                {ofDay.map((lesson) => (
                  <li key={lesson.id}>
                    <LessonBlock lesson={lesson} onOpen={onOpen} showTime />
                  </li>
                ))}
              </ul>
            </li>
          )
        })}
      </ul>
    </>
  )
}

interface WeekRowProps {
  time: string
  days: string[]
  lessons: Lesson[]
  holidays: Map<string, Holiday>
  onOpen: (lesson: Lesson) => void
}

function WeekRow({ time, days, lessons, holidays, onOpen }: WeekRowProps) {
  return (
    <>
      <span className="border-t border-line p-2 text-[13px] font-bold">{time}</span>
      {days.map((day) => (
        <div key={day} className={`flex min-h-14 flex-col gap-1 border-t border-l border-line p-1 ${holidays.has(day) ? 'bg-ink/5' : ''}`}>
          {lessons
            .filter((lesson) => lesson.date === day && timeText(lesson.startTime) === time)
            .map((lesson) => (
              <LessonBlock key={lesson.id} lesson={lesson} onOpen={onOpen} />
            ))}
        </div>
      ))}
    </>
  )
}

function LessonBlock({ lesson, onOpen, showTime = false }: { lesson: Lesson; onOpen: (lesson: Lesson) => void; showTime?: boolean }) {
  const cancelled = lesson.status === 'cancelled'
  const tone = cancelled ? 'bg-ink/5 text-muted-foreground line-through' : lesson.makeupForDate ? 'bg-primary/35' : 'bg-primary'
  return (
    <button
      type="button"
      onClick={() => onOpen(lesson)}
      className={`w-full cursor-pointer rounded-lg border border-line shadow-card px-2 py-1 text-left text-xs leading-tight font-semibold ${tone}`}
    >
      {lesson.makeupForDate ? 'Reposição · ' : ''}
      {studentsLabel(lesson)}
      <span className="block font-normal">
        {lesson.roomName}
        {showTime ? ` · ${timeRange(lesson)}` : ''}
      </span>
    </button>
  )
}
