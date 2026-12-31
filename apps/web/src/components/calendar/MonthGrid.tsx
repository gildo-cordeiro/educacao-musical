import { dayNumber, sameMonth, shortStudents, trialLabel, type CalendarEntry } from '../../lib/calendar'
import type { Holiday } from '../../lib/lessons'
import { cn } from '../../lib/utils'
import { EntryAnchor, type EntryAnchorProps } from './EntryAnchor'
import { entryTone } from './entryStyle'

const MAX_CHIPS = 3
const WEEKDAYS = ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom']
const MONTHS = ['jan', 'fev', 'mar', 'abr', 'mai', 'jun', 'jul', 'ago', 'set', 'out', 'nov', 'dez']

interface MonthGridProps {
  days: string[]
  month: string
  entriesFor: (date: string) => CalendarEntry[]
  holidays: ReadonlyMap<string, Holiday>
  today: string
  selectedKey: string | null
  onSelect: EntryAnchorProps['onSelect']
  renderCard: EntryAnchorProps['renderCard']
  onOpenDay: (date: string) => void
}

export function MonthGrid({ days, month, entriesFor, holidays, today, selectedKey, onSelect, renderCard, onOpenDay }: MonthGridProps) {
  return (
    <div className="overflow-hidden rounded-2xl border border-line bg-surface shadow-card">
      <div className="grid grid-cols-7 border-b border-line">
        {WEEKDAYS.map((weekday) => (
          <span key={weekday} className="p-2.5 text-center text-[11px] font-semibold tracking-widest text-muted-foreground uppercase">
            {weekday}
          </span>
        ))}
      </div>
      <div className="grid auto-rows-[140px] grid-cols-7">
        {days.map((day, index) => {
          const entries = entriesFor(day).sort((a, b) => a.startTime.localeCompare(b.startTime))
          const holiday = holidays.get(day)
          const extra = entries.length - MAX_CHIPS
          const monthIndex = Number(day.slice(5, 7)) - 1
          return (
            <div
              key={day}
              className={cn(
                'flex min-w-0 flex-col gap-1 overflow-hidden border-line p-1.5',
                index % 7 !== 0 && 'border-l',
                index >= 7 && 'border-t',
                !sameMonth(day, month) && 'bg-ink/[.03]',
                holiday && 'bg-ink/[.06]',
              )}
            >
              <div className="flex min-h-7 items-center gap-1.5">
                <button
                  type="button"
                  aria-label={`Abrir o dia ${dayNumber(day)} de ${MONTHS[monthIndex]}`}
                  onClick={() => onOpenDay(day)}
                  className={cn(
                    'flex size-7 cursor-pointer items-center justify-center rounded-full text-[13px] font-semibold transition-colors hover:bg-ink/10',
                    day === today && 'bg-primary hover:bg-primary',
                    !sameMonth(day, month) && day !== today && 'text-muted-foreground',
                  )}
                >
                  {dayNumber(day)}
                </button>
                {dayNumber(day) === 1 && <span className="text-[11px] text-muted-foreground">{MONTHS[monthIndex]}</span>}
                {holiday && <span className="truncate text-[11px] text-muted-foreground">{holiday.name ?? 'Feriado'}</span>}
              </div>
              {entries.slice(0, MAX_CHIPS).map((entry) => (
                <EntryAnchor key={entry.key} entry={entry} selectedKey={selectedKey} desktop onSelect={onSelect} renderCard={renderCard}>
                  <button
                    type="button"
                    aria-pressed={selectedKey === entry.key}
                    className={cn(
                      'flex w-full min-w-0 cursor-pointer gap-1.5 rounded-md px-1.5 py-[3px] text-left text-[11.5px] leading-tight whitespace-nowrap transition-shadow hover:shadow-md focus-visible:ring-2 focus-visible:ring-ring aria-pressed:ring-2 aria-pressed:ring-ring',
                      entryTone(entry, today),
                    )}
                  >
                    <b className="font-bold">{entry.startTime}</b>
                    <span className="truncate">{entry.type === 'lesson' ? shortStudents(entry.lesson, entry.slot) : entry.type === 'trial' ? `Exp. ${trialLabel(entry.lead)}` : 'Livre'}</span>
                  </button>
                </EntryAnchor>
              ))}
              {extra > 0 && (
                <button type="button" onClick={() => onOpenDay(day)} className="cursor-pointer px-1 text-left text-[11.5px] font-semibold text-muted-foreground hover:underline">
                  +{extra} mais
                </button>
              )}
            </div>
          )
        })}
      </div>
    </div>
  )
}
