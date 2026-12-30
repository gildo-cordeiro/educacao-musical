import { describe, expect, it } from 'vitest'
import { slotLabel } from './schedule'

describe('slotLabel', () => {
  it('shows the weekday and the time without seconds', () => {
    expect(slotLabel(2, '17:00:00')).toBe('Ter 17:00')
    expect(slotLabel(0, '09:30')).toBe('Dom 09:30')
  })
})
