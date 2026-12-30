import { describe, expect, it } from 'vitest'
import { shiftMonth } from './months'

describe('shiftMonth', () => {
  it('goes across the year end in both directions', () => {
    expect(shiftMonth('2026-12-01', 1)).toBe('2027-01-01')
    expect(shiftMonth('2027-01-01', -1)).toBe('2026-12-01')
  })
})
