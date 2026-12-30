import type { LucideIcon } from 'lucide-react'
import { Button } from './ui/button'

interface EmptyStateProps {
  icon: LucideIcon
  title: string
  hint?: string
  action?: { label: string; onClick: () => void; secondary?: boolean }
}

export function EmptyState({ icon: IconComponent, title, hint, action }: EmptyStateProps) {
  return (
    <section
      role="status"
      className="flex flex-col items-center gap-1.5 rounded-[20px] border-[1.5px] border-dashed border-ink bg-surface px-6 py-12 text-center md:py-14"
    >
      <span className="mb-2 flex size-16 items-center justify-center rounded-full border-[1.5px] border-ink bg-primary">
        <IconComponent size={28} strokeWidth={1.6} aria-hidden="true" />
      </span>
      <h2 className="m-0 font-display text-2xl font-medium">{title}</h2>
      {hint && <p className="m-0 max-w-sm text-[15px] leading-snug text-muted-foreground">{hint}</p>}
      {action && (
        <Button variant={action.secondary ? 'secondary' : 'default'} className="mt-3" onClick={action.onClick}>
          {action.label}
        </Button>
      )}
    </section>
  )
}
