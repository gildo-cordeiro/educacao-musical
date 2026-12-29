import { describe, expect, it } from 'vitest'
import { formatDate, formatMoney } from './money'

describe('money', () => {
  it('formats reais with the Brazilian separators', () => {
    expect(formatMoney(1234.5).replace(/\s/g, ' ')).toBe('R$ 1.234,50')
  })

  it('formats an ISO date without time zone shifts', () => {
    expect(formatDate('2027-03-01')).toBe('01/03/2027')
  })
})
