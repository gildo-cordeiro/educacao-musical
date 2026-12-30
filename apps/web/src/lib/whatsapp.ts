import type { Invoice } from '../pages/invoicesGateway'
import { formatMoney } from './money'
import { normalizePhone } from './phone'

export interface ReminderContact {
  name: string
  phone: string | null
}

export function whatsAppUrl(phone: string | null, message = ''): string | null {
  const digits = phone ? normalizePhone(phone) : null
  if (!digits) return null
  return message ? `https://wa.me/${digits}?text=${encodeURIComponent(message)}` : `https://wa.me/${digits}`
}

export function canRemind(invoice: Invoice): boolean {
  return invoice.status === 'overdue' || invoice.status === 'due_soon'
}

export function reminderContact(invoice: Invoice): ReminderContact {
  if (invoice.studentPhone?.trim() || !invoice.guardianName) return { name: invoice.studentName, phone: invoice.studentPhone }
  return { name: invoice.guardianName, phone: invoice.guardianPhone }
}

function monthName(isoDate: string): string {
  const [year = 0, month = 1] = isoDate.split('-').map(Number)
  return new Intl.DateTimeFormat('pt-BR', { month: 'long' }).format(new Date(year, month - 1, 1))
}

function shortDate(isoDate: string): string {
  const [, month = '', day = ''] = isoDate.split('-')
  return `${day}/${month}`
}

export function reminderMessage(invoice: Invoice): string {
  const contact = reminderContact(invoice)
  const whose = contact.name === invoice.studentName ? 'sua mensalidade' : `a mensalidade de ${invoice.studentName}`
  const what = `${whose} de ${invoice.instrumentName} referente a ${monthName(invoice.referenceMonth)}, no valor de ${formatMoney(invoice.amount)}`
  const due = shortDate(invoice.dueDate)
  const body =
    invoice.status === 'overdue'
      ? `Passando para lembrar que ${what}, venceu em ${due} e ainda está em aberto. Se já pagou, por favor desconsidere.`
      : `Passando para lembrar que ${what}, vence em ${due}.`
  return `Olá, ${contact.name}! Aqui é da escola de música. ${body}`
}

export function reminderUrl(invoice: Invoice): string | null {
  return whatsAppUrl(reminderContact(invoice).phone, reminderMessage(invoice))
}
