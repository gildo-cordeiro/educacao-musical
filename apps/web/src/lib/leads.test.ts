import { describe, expect, it } from 'vitest'
import { confirmationMessage, toTrialIso, trialDate, trialText, trialTime, upcomingTrials, whatsAppUrl, type Lead } from './leads'

function lead(overrides: Partial<Lead> = {}): Lead {
  return {
    id: 1,
    name: 'Marina Costa',
    phone: '(85) 90000-0000',
    instrumentId: 1,
    instrumentName: 'Violão',
    teacherId: 1,
    teacherName: 'Rodrigo Mendes',
    trialClassAt: '2027-01-06T18:00:00Z',
    status: 'scheduled',
    studentId: null,
    ...overrides,
  }
}

describe('trial class time', () => {
  it('reads the instant in the school time zone', () => {
    expect(trialDate('2027-01-06T18:00:00Z')).toBe('2027-01-06')
    expect(trialTime('2027-01-06T18:00:00Z')).toBe('15:00')
    expect(trialDate('2027-01-07T01:30:00Z')).toBe('2027-01-06')
  })

  it('builds the instant to send from the typed date and time', () => {
    expect(toTrialIso('2027-01-06', '15:00')).toBe('2027-01-06T15:00:00-03:00')
    expect(trialTime(toTrialIso('2027-01-06', '15:00'))).toBe('15:00')
  })

  it('writes the day for the list', () => {
    expect(trialText(lead())).toBe('Qua 06/01')
    expect(trialText(lead({ trialClassAt: null }))).toBe('')
  })
})

describe('upcomingTrials', () => {
  it('keeps scheduled trials from today on, soonest first', () => {
    const leads = [
      lead({ id: 1, trialClassAt: '2027-01-08T18:00:00Z' }),
      lead({ id: 2, trialClassAt: '2027-01-06T18:00:00Z' }),
      lead({ id: 3, trialClassAt: '2026-12-20T18:00:00Z' }),
      lead({ id: 4, status: 'attended' }),
    ]
    expect(upcomingTrials(leads, '2027-01-01').map((item) => item.id)).toEqual([2, 1])
  })
})

describe('WhatsApp', () => {
  it('builds the link with the country code and the confirmation text', () => {
    const url = whatsAppUrl(lead()) ?? ''
    expect(url.startsWith('https://wa.me/5585900000000?text=')).toBe(true)
    expect(decodeURIComponent(url)).toContain('Confirmando sua aula experimental de Violão no dia 06/01 às 15:00')
    expect(confirmationMessage(lead())).toContain('Olá, Marina Costa!')
  })

  it('has no link without a valid phone', () => {
    expect(whatsAppUrl(lead({ phone: null }))).toBeNull()
    expect(whatsAppUrl(lead({ phone: '1234' }))).toBeNull()
  })
})
