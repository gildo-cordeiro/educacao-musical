import { describe, expect, it } from 'vitest'
import { ageFrom, formatCnpj, formatCpf, formatPhone } from './formatters'

describe('formatters', () => {
  it('formats a phone as it is typed and drops the country code', () => {
    expect(formatPhone('85')).toBe('(85')
    expect(formatPhone('859999')).toBe('(85) 9999')
    expect(formatPhone('85999991111')).toBe('(85) 99999-1111')
    expect(formatPhone('8533334444')).toBe('(85) 3333-4444')
    expect(formatPhone('+55 85 99999-1111')).toBe('(85) 99999-1111')
    expect(formatPhone('')).toBe('')
  })

  it('formats a CPF as it is typed', () => {
    expect(formatCpf('12345678909')).toBe('123.456.789-09')
    expect(formatCpf('1234')).toBe('123.4')
  })

  it('turns the age on the birthday, not before', () => {
    expect(ageFrom('2010-05-20', '2026-05-19')).toBe(15)
    expect(ageFrom('2010-05-20', '2026-05-20')).toBe(16)
  })
})

describe('formatCnpj', () => {
  it('masks as the user types and ignores the extra digits', () => {
    expect(formatCnpj('12')).toBe('12')
    expect(formatCnpj('12345678')).toBe('12.345.678')
    expect(formatCnpj('12345678000195')).toBe('12.345.678/0001-95')
    expect(formatCnpj('1234567800019599')).toBe('12.345.678/0001-95')
  })
})
