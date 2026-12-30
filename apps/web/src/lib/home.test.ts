import { describe, expect, it } from 'vitest'
import { alertText, attentionBadge, firstName, greeting, hourLabel, plural } from './home'

describe('home helpers', () => {
  it('greets by the hour', () => {
    expect(greeting(8)).toBe('Bom dia')
    expect(greeting(14)).toBe('Boa tarde')
    expect(greeting(20)).toBe('Boa noite')
  })

  it('uses the first name', () => {
    expect(firstName('  Gildo Cordeiro ')).toBe('Gildo')
  })

  it('pluralizes', () => {
    expect(plural(1, 'dia', 'dias')).toBe('1 dia')
    expect(plural(20, 'dia', 'dias')).toBe('20 dias')
  })

  it('labels hours', () => {
    expect(hourLabel('15:00:00')).toBe('15h')
    expect(hourLabel('16:30')).toBe('16h30')
  })

  it('badges overdue and due-today invoices, not payouts', () => {
    const base = { title: 'A', detail: 'B', dueDate: null, amount: 1 }
    expect(attentionBadge({ ...base, kind: 'overdue_invoice', daysLate: 3 })).toEqual({ text: '3 dias', late: true })
    expect(attentionBadge({ ...base, kind: 'due_invoice', daysLate: 0 })).toEqual({ text: 'Hoje', late: false })
    expect(attentionBadge({ ...base, kind: 'payout', daysLate: 0 })).toBeNull()
  })

  it('writes the alert line only when there is something', () => {
    expect(alertText(0, 0)).toBeNull()
    expect(alertText(3, 2)).toBe('3 mensalidades atrasadas e 2 vencem hoje')
    expect(alertText(0, 1)).toBe('1 vence hoje')
  })
})
