import { CalendarDays, CalendarOff } from 'lucide-react'
import { EmptyState } from '../components/EmptyState'
import { Badge } from '../components/ui/badge'
import { Button } from '../components/ui/button'
import { lessonSituation, pendingMakeups, studentsLabel, timeText, type AttendanceRow, type Holiday, type Lesson } from '../lib/lessons'
import { listBox, listItems, listRow } from '../lib/utils'

interface DayListProps {
  lessons: Lesson[]
  holiday: Holiday | undefined
  today: string
  onOpen: (lesson: Lesson) => void
  onMakeup: (lesson: Lesson, row: AttendanceRow) => void
  canRecord?: boolean
  canMakeup?: boolean
  ownTeacherId?: number | null
}

export function DayList({ lessons, holiday, today, onOpen, onMakeup, canRecord = true, canMakeup = true, ownTeacherId = null }: DayListProps) {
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
                      canMakeup && (ownTeacherId === null || lesson.teacherId === ownTeacherId) && <Button onClick={() => onMakeup(lesson, pending)}>Agendar reposição</Button>
                    ) : (
                      canRecord && (ownTeacherId === null || lesson.teacherId === ownTeacherId) && (
                        <Button variant={situation.label === 'A registrar' ? 'default' : 'secondary'} onClick={() => onOpen(lesson)}>
                          Registrar
                        </Button>
                      )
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
