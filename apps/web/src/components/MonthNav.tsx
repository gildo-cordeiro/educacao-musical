import { Icon } from './Icon'
import { monthTitle, shiftMonth } from '../lib/months'

interface MonthNavProps {
  month: string
  onChange: (month: string) => void
}

export function MonthNav({ month, onChange }: MonthNavProps) {
  return (
    <nav className="inline-flex items-center gap-1 rounded-[14px] border-[1.5px] border-ink bg-surface p-1" aria-label="Mês">
      <button aria-label="Mês anterior" className="flex size-11 items-center justify-center" onClick={() => onChange(shiftMonth(month, -1))}>
        <Icon name="previous" />
      </button>
      <span className="min-w-36 text-center font-semibold first-letter:uppercase">{monthTitle(month)}</span>
      <button aria-label="Próximo mês" className="flex size-11 items-center justify-center" onClick={() => onChange(shiftMonth(month, 1))}>
        <Icon name="next" />
      </button>
    </nav>
  )
}
