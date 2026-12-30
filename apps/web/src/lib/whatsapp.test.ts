import { describe, expect, it } from 'vitest'
import type { Invoice } from '../pages/invoicesGateway'
import { canRemind, reminderContact, reminderMessage, reminderUrl, whatsAppUrl } from './whatsapp'

const invoice: Invoice = {
  id: 1,
  referenceMonth: '2026-12-01',
  dueDate: '2026-12-10',
  amount: 270,
  status: 'overdue',
  paidOn: null,
  paymentMethod: null,
  schoolNet: null,
  studentName: 'Marina Costa',
  studentPhone: '(85) 98888-7777',
  guardianName: 'Paulo Costa',
  guardianPhone: '(85) 97777-6666',
  instrumentName: 'Violão',
}

describe('whatsAppUrl', () => {
  it('builds a wa.me link with the country code and the encoded text', () => {
    expect(whatsAppUrl('(85) 98888-7777')).toBe('https://wa.me/5585988887777')
    expect(whatsAppUrl('85988887777', 'Olá, tudo bem?')).toBe('https://wa.me/5585988887777?text=Ol%C3%A1%2C%20tudo%20bem%3F')
  })

  it('gives nothing without a usable phone', () => {
    expect(whatsAppUrl(null)).toBeNull()
    expect(whatsAppUrl('123')).toBeNull()
  })
})

describe('reminder', () => {
  it('only reminds open invoices that are late or about to be', () => {
    expect(canRemind(invoice)).toBe(true)
    expect(canRemind({ ...invoice, status: 'due_soon' })).toBe(true)
    expect(canRemind({ ...invoice, status: 'open' })).toBe(false)
    expect(canRemind({ ...invoice, status: 'paid' })).toBe(false)
  })

  it('writes to the student, or to the guardian when the student has no phone', () => {
    expect(reminderContact(invoice)).toEqual({ name: 'Marina Costa', phone: '(85) 98888-7777' })
    expect(reminderContact({ ...invoice, studentPhone: null })).toEqual({ name: 'Paulo Costa', phone: '(85) 97777-6666' })
    expect(reminderContact({ ...invoice, studentPhone: null, guardianName: null })).toEqual({ name: 'Marina Costa', phone: null })
  })

  it('words an overdue and an upcoming reminder differently', () => {
    expect(reminderMessage(invoice)).toContain('Olá, Marina Costa!')
    expect(reminderMessage(invoice)).toContain('sua mensalidade de Violão referente a dezembro')
    expect(reminderMessage(invoice)).toContain('venceu em 10/12 e ainda está em aberto')
    const soon = reminderMessage({ ...invoice, status: 'due_soon', studentPhone: null })
    expect(soon).toContain('Olá, Paulo Costa!')
    expect(soon).toContain('a mensalidade de Marina Costa de Violão')
    expect(soon).toContain('vence em 10/12.')
  })

  it('has no link when there is no phone to write to', () => {
    expect(reminderUrl({ ...invoice, studentPhone: null, guardianPhone: null })).toBeNull()
    expect(reminderUrl(invoice)).toContain('https://wa.me/5585988887777?text=')
  })
})
