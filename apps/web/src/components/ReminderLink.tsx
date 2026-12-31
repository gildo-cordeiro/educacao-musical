import { MessageCircle } from 'lucide-react'
import type { Invoice } from '../pages/invoicesGateway'
import { canRemind, reminderUrl } from '../lib/whatsapp'
import { Button } from './ui/button'

export function ReminderLink({ invoice, size }: { invoice: Invoice; size?: 'sm' }) {
  const url = canRemind(invoice) ? reminderUrl(invoice) : null
  if (!url) return null
  return (
    <Button variant="secondary" size={size} asChild>
      <a href={url} target="_blank" rel="noreferrer" aria-label={`Lembrar ${invoice.studentName} pelo WhatsApp`}>
        <MessageCircle aria-hidden="true" />
        Lembrar
      </a>
    </Button>
  )
}
