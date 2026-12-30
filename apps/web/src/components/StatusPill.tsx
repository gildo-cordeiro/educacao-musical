import type { Invoice } from '../pages/invoicesGateway'
import { Badge } from './ui/badge'

const LOOK: Record<Invoice['status'], { label: string; variant: 'success' | 'danger' | 'warning' | 'neutral' }> = {
  paid: { label: 'Paga', variant: 'success' },
  overdue: { label: 'Atrasada', variant: 'danger' },
  due_soon: { label: 'A vencer', variant: 'warning' },
  open: { label: 'Aberta', variant: 'neutral' },
}

export function StatusPill({ status }: { status: Invoice['status'] }) {
  const look = LOOK[status]
  return <Badge variant={look.variant}>{look.label}</Badge>
}
