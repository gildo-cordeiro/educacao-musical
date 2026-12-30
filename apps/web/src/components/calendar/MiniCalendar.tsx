import { ChevronLeft, ChevronRight } from 'lucide-react'
import { useEffect, useState } from 'react'
import { addMonths, dayNumber, monthDays, sameMonth, viewTitle } from '../../lib/calendar'
import { longDate, weekDays } from '../../lib/lessons'
import { cn } from '../../lib/utils'
import { Button } from '../ui/button'

const INITIALS = ['S', 'T', 'Q', 'Q', 'S', 'S', 'D']

interface MiniCalendarProps {
  date: string
  today: string
  highlightWeek: boolean
  hasClasses: (date: string) => boolean
  onPick: (date: string) => void
  className?: string
  large?: boolean
}

export function MiniCalendar({ date, today, highlightWeek, hasClasses, onPick, className, large = false }: MiniCalendarProps) {
  const [shown, setShown] = useState(date)
  useEffect(() => setShown(date), [date])
  const week = highlightWeek ? weekDays(date) : []
  const days = monthDays(shown)

  return (
    <div className={cn('rounded-2xl border border-line bg-surface p-3.5 shadow-card', className)}>
      <div className="mb-2 flex items-center justify-between">
        <span className="text-sm font-semibold">{viewTitle('month', shown)}</span>
        <span className="flex gap-0.5">
          <Button variant="ghost" size="icon-sm" aria-label="Mês anterior" onClick={() => setShown((current) => addMonths(current, -1))}>
            <ChevronLeft aria-hidden="true" />
          </Button>
          <Button variant="ghost" size="icon-sm" aria-label="Próximo mês" onClick={() => setShown((current) => addMonths(current, 1))}>
            <ChevronRight aria-hidden="true" />
          </Button>
        </span>
      </div>
      <div className="grid grid-cols-7 gap-y-0.5 text-center text-xs">
        {INITIALS.map((initial, index) => (
          <span key={index} className="pb-1 text-[11px] font-semibold text-muted-foreground">
            {initial}
          </span>
        ))}
        {days.map((day, index) => {
          const inWeek = week.includes(day)
          const isToday = day === today
          return (
            <button
              key={day}
              type="button"
              aria-label={longDate(day)}
              aria-current={isToday ? 'date' : undefined}
              aria-pressed={day === date}
              onClick={() => onPick(day)}
              className={cn(
                'relative flex cursor-pointer items-center justify-center font-medium transition-colors hover:bg-ink/10 focus-visible:ring-2 focus-visible:ring-ring',
                large ? 'h-10 text-sm' : 'h-[30px]',
                !sameMonth(day, shown) && 'text-muted-foreground/70',
                inWeek && 'bg-primary/25 hover:bg-primary/35',
                inWeek && index % 7 === 0 && 'rounded-l-full',
                inWeek && index % 7 === 6 && 'rounded-r-full',
                !inWeek && 'rounded-full',
                day === date && !highlightWeek && 'bg-ink/10',
                isToday && 'rounded-full bg-primary font-bold hover:bg-primary',
              )}
            >
              {dayNumber(day)}
              {hasClasses(day) && <span className={cn('absolute bottom-0.5 size-1 rounded-full', isToday ? 'bg-ink' : 'bg-accent-strong')} aria-hidden="true" />}
            </button>
          )
        })}
      </div>
    </div>
  )
}
