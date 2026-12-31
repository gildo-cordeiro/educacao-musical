import type { CalendarEntry } from '../../lib/calendar'

export function entryTone(entry: CalendarEntry, today: string): string {
  if (entry.type === 'trial') return 'border border-ink/40 border-l-[6px] border-l-accent-strong bg-surface text-ink'
  if (entry.type === 'free') {
    return entry.slot.active
      ? 'border-[1.5px] border-dashed border-accent-strong bg-surface/60 text-warning-ink shadow-none'
      : 'border border-dashed border-line-strong bg-[repeating-linear-gradient(135deg,var(--color-neutral-soft)_0_5px,var(--color-surface)_5px_10px)] text-muted-foreground shadow-none'
  }
  const { lesson } = entry
  if (lesson.status === 'cancelled') return 'border border-line-strong bg-neutral-soft text-muted-foreground line-through'
  if (lesson.makeupForDate || lesson.movedFromDate) return 'border border-ink/30 bg-primary/35'
  if (entry.date < today) return 'border border-ink/30 bg-primary/60'
  return 'border border-ink/40 bg-primary'
}
