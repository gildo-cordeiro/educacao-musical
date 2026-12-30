import { Icon } from './Icon'
import { monthTitle, shiftMonth } from '../lib/months'
import { Button } from './ui/button'

interface MonthNavProps {
  month: string
  onChange: (month: string) => void
}

export function MonthNav({ month, onChange }: MonthNavProps) {
  return (
    <nav className="inline-flex items-center gap-1 rounded-[14px] border border-line shadow-card bg-surface p-1" aria-label="Mês">
      <Button variant="ghost" size="icon" aria-label="Mês anterior" onClick={() => onChange(shiftMonth(month, -1))}>
        <Icon name="previous" />
      </Button>
      <span className="min-w-36 text-center font-semibold first-letter:uppercase">{monthTitle(month)}</span>
      <Button variant="ghost" size="icon" aria-label="Próximo mês" onClick={() => onChange(shiftMonth(month, 1))}>
        <Icon name="next" />
      </Button>
    </nav>
  )
}
