import { Check, Circle, MoveRight, Repeat, Sparkles } from 'lucide-react'
import { entryEnd, hasEnded, lessonTitle, shortStudents, trialLabel, type CalendarEntry } from '../../lib/calendar'
import { dayMonth, lessonSituation } from '../../lib/lessons'
import { cn } from '../../lib/utils'
import { entryTone } from './entryStyle'

interface EntryBlockProps {
  entry: CalendarEntry
  today: string
  narrow: boolean
  detailed?: boolean
  className?: string
  style?: React.CSSProperties
  selected?: boolean
}

export function EntryBlock({ entry, today, narrow, detailed = false, className, style, selected = false, ...rest }: EntryBlockProps & Omit<React.ComponentProps<'button'>, 'style' | 'className'>) {
  const first = (name: string) => name.split(' ')[0] ?? name
  let title: string
  let sub: string
  let marker: React.ReactNode = null
  let repeats = false
  if (entry.type === 'trial') {
    title = detailed ? entry.lead.name : trialLabel(entry.lead)
    sub = narrow ? 'Exp.' : ['Experimental', entry.lead.instrumentName].filter(Boolean).join(' · ')
    if (detailed) sub = `${entry.startTime} · Experimental · ${[entry.lead.instrumentName, entry.lead.teacherName].filter(Boolean).join(' · ')}`
    marker = <Sparkles size={13} strokeWidth={2.2} className="text-accent-strong" aria-hidden="true" />
  } else if (entry.type === 'free') {
    title = entry.slot.active ? 'Livre' : 'Desativado'
    sub = narrow ? entry.slot.roomName.replace('Sala ', 'S') : `${entry.slot.roomName} · ${first(entry.slot.teacherName)}`
    if (detailed) title = `${title} · ${entry.startTime}`
    if (detailed) sub = `${entry.slot.roomName} · ${entry.slot.teacherName} · ${entry.slot.kind === 'group' ? `Grupo, ${entry.slot.capacity} vagas` : 'Individual'}`
  } else {
    const { lesson, slot } = entry
    title = narrow ? shortStudents(lesson, slot) : detailed ? lessonTitle(lesson) : slot?.kind === 'group' ? `Grupo (${lesson.attendance.length})` : lessonTitle(lesson)
    sub = narrow
      ? lesson.roomName.replace('Sala ', 'S')
      : detailed
        ? `${entry.startTime} · ${lesson.roomName} · ${lesson.teacherName}`
        : `${lesson.roomName} · ${first(lesson.teacherName)}`
    repeats = !narrow && !lesson.makeupForDate && !lesson.movedFromDate && lesson.status !== 'cancelled'
    if (!narrow && lesson.movedToDate) sub = `Movida para ${dayMonth(lesson.movedToDate)}`
    const label = lessonSituation(lesson, today).label
    if (!narrow && lesson.status !== 'cancelled') {
      if (label === 'Presente') marker = <Check size={13} strokeWidth={3} className="text-success" aria-label="Presença registrada" />
      if (label === 'A registrar' && hasEnded(entry)) marker = <Circle size={9} strokeWidth={0} className="fill-danger" aria-label="A registrar" />
    }
  }
  return (
    <button
      type="button"
      aria-label={`${title}, ${sub}, ${entry.startTime} a ${entryEnd(entry)}`}
      aria-pressed={selected}
      className={cn(
        'absolute cursor-pointer overflow-hidden rounded-lg px-1.5 py-1 text-left text-xs leading-tight shadow-card transition-[transform,box-shadow] hover:z-10 hover:shadow-md focus-visible:z-10 focus-visible:ring-2 focus-visible:ring-ring aria-pressed:z-10 aria-pressed:ring-2 aria-pressed:ring-ring',
        detailed && 'px-2.5 py-1.5 text-[13.5px]',
        entryTone(entry, today),
        className,
      )}
      style={style}
      {...rest}
    >
      <span className={cn('block font-semibold', narrow ? 'line-clamp-2 break-words' : 'truncate')}>{title}</span>
      {!narrow && <span className={cn('block truncate text-[11px]', entry.type === 'lesson' && 'text-ink/80', detailed && 'text-xs')}>{sub}</span>}
      {marker && <span className="absolute top-1 right-1.5">{marker}</span>}
      {!narrow && entry.type === 'lesson' && entry.lesson.movedFromDate && <MoveRight size={13} className="absolute right-1.5 bottom-1 opacity-70" aria-label="Aula movida" />}
      {repeats && <Repeat size={12} className="absolute right-1.5 bottom-1 opacity-70" aria-hidden="true" />}
    </button>
  )
}
