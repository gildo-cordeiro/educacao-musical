import { describe, expect, it } from 'vitest'
import { loginEmail, normalizePhone } from './phone'

describe('normalizePhone', () => {
  it('adds the country code to a phone with area code', () => {
    expect(normalizePhone('(85) 98888-7777')).toBe('5585988887777')
  })

  it('refuses a phone that is too short', () => {
    expect(normalizePhone('8888-7777')).toBeNull()
  })
})

describe('loginEmail', () => {
  it('keeps an e-mail lowercased and trimmed', () => {
    expect(loginEmail('  Dono@Escola.com ')).toBe('dono@escola.com')
  })

  it('turns a teacher phone into the login address', () => {
    expect(loginEmail('(85) 98888-7777')).toBe('5585988887777@tel.invalid')
  })

  it('returns null for an invalid phone', () => {
    expect(loginEmail('123')).toBeNull()
  })
})
