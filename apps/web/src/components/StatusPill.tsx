import type { Invoice } from '../pages/invoicesGateway'

const LOOK: Record<Invoice['status'], { label: string; classes: string }> = {
  paid: { label: 'Paga', classes: 'bg-success-soft text-success' },
  overdue: { label: 'Atrasada', classes: 'bg-danger-soft text-danger-ink' },
  due_soon: { label: 'A vencer', classes: 'bg-warning-soft text-warning-ink' },
  open: { label: 'Aberta', classes: 'bg-neutral-soft text-muted-foreground' },
}

export function StatusPill({ status }: { status: Invoice['status'] }) {
  const look = LOOK[status]
  return <span className={`inline-block rounded-full px-3 py-1 text-[13px] font-semibold ${look.classes}`}>{look.label}</span>
}
