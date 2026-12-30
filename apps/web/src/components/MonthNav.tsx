import { monthTitle, shiftMonth } from '../lib/months'

interface MonthNavProps {
  month: string
  onChange: (month: string) => void
}

export function MonthNav({ month, onChange }: MonthNavProps) {
  return (
    <nav className="flex items-center justify-between rounded-xl border-[1.5px] border-ink bg-surface p-2" aria-label="Mês">
      <button aria-label="Mês anterior" className="px-3 py-1" onClick={() => onChange(shiftMonth(month, -1))}>
        ‹
      </button>
      <span className="first-letter:uppercase">{monthTitle(month)}</span>
      <button aria-label="Próximo mês" className="px-3 py-1" onClick={() => onChange(shiftMonth(month, 1))}>
        ›
      </button>
    </nav>
  )
}
