import { Slot } from 'radix-ui'
import type { ReactElement, ReactNode } from 'react'
import type { CalendarEntry } from '../../lib/calendar'
import { Popover, PopoverContent, PopoverTrigger } from '../ui/popover'

export interface EntryAnchorProps {
  entry: CalendarEntry
  selectedKey: string | null
  desktop: boolean
  onSelect: (entry: CalendarEntry | null) => void
  renderCard: (entry: CalendarEntry) => ReactNode
  children: ReactElement
}

export function EntryAnchor({ entry, selectedKey, desktop, onSelect, renderCard, children }: EntryAnchorProps) {
  if (!desktop) return <Slot.Root onClick={() => onSelect(entry)}>{children}</Slot.Root>
  return (
    <Popover open={selectedKey === entry.key} onOpenChange={(open) => onSelect(open ? entry : null)}>
      <PopoverTrigger asChild>{children}</PopoverTrigger>
      <PopoverContent align="start" side="right">
        {renderCard(entry)}
      </PopoverContent>
    </Popover>
  )
}
