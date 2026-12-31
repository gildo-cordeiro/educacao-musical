import { Repeat } from 'lucide-react'
import { lessonTitle, type CalendarEntry } from '../../lib/calendar'
import { dayMonth, lessonSituation } from '../../lib/lessons'
import { cn } from '../../lib/utils'
import { Badge } from '../ui/badge'
import { EntryAnchor, type EntryAnchorProps } from './EntryAnchor'

interface AgendaRowsProps {
  entries: CalendarEntry[]
  today: string
  selectedKey: string | null
  onSelect: EntryAnchorProps['onSelect']
  renderCard: EntryAnchorProps['renderCard']
  emptyText?: string
}

export function AgendaRows({ entries, today, selectedKey, onSelect, renderCard, emptyText = 'Sem aulas.' }: AgendaRowsProps) {
  const sorted = [...entries].sort((a, b) => a.startTime.localeCompare(b.startTime))
  if (sorted.length === 0) return <p className="m-0 rounded-2xl border border-line bg-surface p-4 text-sm text-muted-foreground shadow-card">{emptyText}</p>
  return (
    <ul className="m-0 flex list-none flex-col overflow-hidden rounded-2xl border border-line bg-surface p-0 shadow-card">
      {sorted.map((entry) => {
        const free = entry.type === 'free'
        const lesson = entry.type === 'lesson' ? entry.lesson : null
        return (
          <li key={entry.key} className="border-t border-line first:border-t-0">
            <EntryAnchor entry={entry} selectedKey={selectedKey} desktop={false} onSelect={onSelect} renderCard={renderCard}>
              <button
                type="button"
                className={cn(
                  'grid w-full cursor-pointer grid-cols-[58px_minmax(0,1fr)_auto] items-center gap-2.5 px-3.5 py-3 text-left transition-colors hover:bg-ink/[.04] focus-visible:ring-2 focus-visible:ring-ring',
                  free && 'bg-primary/10',
                  selectedKey === entry.key && 'bg-ink/[.06]',
                )}
              >
                <span className="font-bold">
                  {entry.startTime}
                  <span className="block text-xs font-medium text-muted-foreground">{entry.durationMin} min</span>
                </span>
                <span className="min-w-0">
                  <span className={cn('block truncate font-semibold', free && 'text-warning-ink', lesson?.status === 'cancelled' && 'line-through')}>
                    {entry.type === 'trial' ? `Aula experimental · ${entry.lead.name}` : entry.type === 'free' ? (entry.slot.active ? 'Horário livre' : 'Horário desativado') : lessonTitle(entry.lesson)}
                  </span>
                  <span className="block truncate text-[13px] text-muted-foreground">
                    {entry.type === 'trial' ? [entry.lead.instrumentName, entry.lead.teacherName].filter(Boolean).join(' · ') : entry.type === 'free' ? `${entry.slot.roomName} · ${entry.slot.teacherName}` : `${entry.lesson.roomName} · ${entry.lesson.teacherName}`}
                  </span>
                </span>
                <RowBadge entry={entry} today={today} />
              </button>
            </EntryAnchor>
          </li>
        )
      })}
    </ul>
  )
}

function RowBadge({ entry, today }: { entry: CalendarEntry; today: string }) {
  if (entry.type === 'trial') return <Badge variant="warning">Experimental</Badge>
  if (entry.type === 'free') return <Badge variant={entry.slot.active ? 'success' : 'neutral'}>{entry.slot.active ? 'Livre' : 'Desativado'}</Badge>
  if (entry.lesson.movedToDate) return <Badge variant="neutral">Movida para {dayMonth(entry.lesson.movedToDate)}</Badge>
  if (entry.lesson.movedFromDate) return <Badge variant="warning">Movida</Badge>
  if (entry.lesson.makeupForDate) return <Badge variant="warning">Reposição</Badge>
  if (entry.date <= today) {
    const situation = lessonSituation(entry.lesson, today)
    return <Badge variant={situation.variant}>{situation.label}</Badge>
  }
  return <Repeat size={15} className="text-muted-foreground" aria-label="Repete toda semana" />
}
