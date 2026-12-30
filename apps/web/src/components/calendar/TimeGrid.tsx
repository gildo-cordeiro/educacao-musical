import { CalendarOff, Plus } from 'lucide-react'
import { useEffect, useMemo, useState, type ReactNode } from 'react'
import { dayNumber, hourBounds, minutesOf, placeEntries, slotFromPointer, weekdayShort, type CalendarEntry } from '../../lib/calendar'
import type { Holiday } from '../../lib/lessons'
import { cn } from '../../lib/utils'
import { EntryAnchor, type EntryAnchorProps } from './EntryAnchor'
import { EntryBlock } from './EntryBlock'

const HOUR_HEIGHT = 48

interface TimeGridProps {
  days: string[]
  entriesFor: (date: string) => CalendarEntry[]
  holidays: ReadonlyMap<string, Holiday>
  today: string
  selectedKey: string | null
  desktop: boolean
  onSelect: EntryAnchorProps['onSelect']
  renderCard: EntryAnchorProps['renderCard']
  onOpenDay?: (date: string) => void
  onEmptyClick?: (date: string, time: string) => void
  dayAction?: ReactNode
}

function useNowMinutes(): number {
  const read = () => {
    const now = new Date()
    return now.getHours() * 60 + now.getMinutes()
  }
  const [now, setNow] = useState(read)
  useEffect(() => {
    const timer = window.setInterval(() => setNow(read()), 60_000)
    return () => window.clearInterval(timer)
  }, [])
  return now
}

export function TimeGrid({ days, entriesFor, holidays, today, selectedKey, desktop, onSelect, renderCard, onOpenDay, onEmptyClick, dayAction }: TimeGridProps) {
  const now = useNowMinutes()
  const [ghost, setGhost] = useState<{ date: string; time: string } | null>(null)
  const perDay = useMemo(() => days.map((day) => ({ day, entries: entriesFor(day) })), [days, entriesFor])
  const { from, to } = useMemo(() => hourBounds(perDay.flatMap((item) => item.entries)), [perDay])
  const hours = to - from
  const single = days.length === 1
  const columns = `52px repeat(${days.length}, minmax(0, 1fr))`
  const height = hours * HOUR_HEIGHT

  return (
    <div className="overflow-hidden rounded-2xl border border-line bg-surface shadow-card">
      <div className="grid border-b border-line" style={{ gridTemplateColumns: columns }}>
        <span />
        {days.map((day) => {
          const isToday = day === today
          const holiday = holidays.get(day)
          return (
            <div key={day} className={cn('relative flex flex-col items-center gap-0.5 border-l border-line px-1 pt-2.5 pb-2', single && 'items-start px-4')}>
              <span className={cn('text-[11px] font-semibold tracking-widest uppercase', isToday ? 'text-foreground' : 'text-muted-foreground')}>{weekdayShort(day)}</span>
              {onOpenDay && !single ? (
                <button
                  type="button"
                  aria-label={`Abrir o dia ${dayNumber(day)}`}
                  onClick={() => onOpenDay(day)}
                  className={cn('flex size-9 cursor-pointer items-center justify-center rounded-full text-xl font-semibold transition-colors hover:bg-ink/10', isToday && 'bg-primary hover:bg-primary')}
                >
                  {dayNumber(day)}
                </button>
              ) : (
                <span className={cn('flex size-9 items-center justify-center rounded-full text-xl font-semibold', isToday && 'bg-primary')}>{dayNumber(day)}</span>
              )}
              {holiday && <span className="max-w-full truncate text-[11px] text-muted-foreground">Feriado</span>}
              {single && dayAction && <div className="absolute top-3 right-4">{dayAction}</div>}
            </div>
          )
        })}
      </div>
      <div className="grid" style={{ gridTemplateColumns: columns }}>
        <div className="relative" style={{ height }}>
          {Array.from({ length: hours - 1 }, (_, index) => (
            <span key={index} className="absolute right-2 -translate-y-1/2 text-[11px] font-medium text-muted-foreground" style={{ top: (index + 1) * HOUR_HEIGHT }}>
              {String(from + index + 1).padStart(2, '0')}:00
            </span>
          ))}
        </div>
        {perDay.map(({ day, entries }) => {
          const holiday = holidays.get(day)
          const showNow = day === today && now >= from * 60 && now <= to * 60
          return (
            <div
              key={day}
              data-testid={`column-${day}`}
              className={cn('relative border-l border-line', holiday && 'bg-ink/5', day === today && !holiday && 'bg-primary/[.07]')}
              style={{ height, backgroundImage: 'linear-gradient(to bottom, var(--color-line) 1px, transparent 1px)', backgroundSize: `100% ${HOUR_HEIGHT}px` }}
              onMouseMove={
                onEmptyClick && !holiday
                  ? (event) => {
                      if (!event.currentTarget.contains(event.target as Node) || (event.target as HTMLElement).closest('button')) return setGhost(null)
                      const top = event.currentTarget.getBoundingClientRect().top
                      setGhost({ date: day, time: slotFromPointer(event.clientY - top, HOUR_HEIGHT, from) })
                    }
                  : undefined
              }
              onMouseLeave={() => setGhost(null)}
              onClick={
                onEmptyClick && !holiday
                  ? (event) => {
                      if (!event.currentTarget.contains(event.target as Node) || (event.target as HTMLElement).closest('button')) return
                      const top = event.currentTarget.getBoundingClientRect().top
                      onEmptyClick(day, slotFromPointer(event.clientY - top, HOUR_HEIGHT, from))
                    }
                  : undefined
              }
            >
              {holiday && (
                <div className="absolute inset-x-1.5 top-2 flex flex-col items-center gap-1 text-center text-xs font-semibold text-muted-foreground">
                  <CalendarOff size={16} aria-hidden="true" />
                  <span className="max-w-full truncate">{holiday.name ?? 'Feriado'}</span>
                </div>
              )}
              {placeEntries(entries).map(({ entry, column, columns: count }) => {
                const start = minutesOf(entry.startTime) - from * 60
                return (
                  <EntryAnchor key={entry.key} entry={entry} selectedKey={selectedKey} desktop={desktop} onSelect={onSelect} renderCard={renderCard}>
                    <EntryBlock
                      entry={entry}
                      today={today}
                      narrow={count > 1 && !single}
                      detailed={single}
                      selected={selectedKey === entry.key}
                      style={{
                        top: (start / 60) * HOUR_HEIGHT + 1,
                        height: (entry.durationMin / 60) * HOUR_HEIGHT - 2,
                        left: `calc(${(column / count) * 100}% + 2px)`,
                        width: `calc(${100 / count}% - 4px)`,
                      }}
                    />
                  </EntryAnchor>
                )
              })}
              {ghost && ghost.date === day && (
                <div
                  className="pointer-events-none absolute inset-x-1 z-[1] flex items-center gap-1 rounded-lg border-[1.5px] border-dashed border-ink bg-primary/25 px-2 text-[11.5px] font-semibold whitespace-nowrap"
                  style={{ top: ((minutesOf(ghost.time) - from * 60) / 60) * HOUR_HEIGHT + 1, height: HOUR_HEIGHT - 2 }}
                >
                  <Plus size={13} aria-hidden="true" />
                  Novo horário
                </div>
              )}
              {showNow && (
                <div className="pointer-events-none absolute inset-x-0 z-[2] border-t-2 border-ink" style={{ top: ((now - from * 60) / 60) * HOUR_HEIGHT }}>
                  <span className="absolute -top-[6px] -left-[5px] size-2.5 rounded-full bg-ink" />
                </div>
              )}
            </div>
          )
        })}
      </div>
    </div>
  )
}
