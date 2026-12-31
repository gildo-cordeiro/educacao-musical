import { describe, expect, it } from 'vitest'
import { emailProblem, phoneProblem } from './contactForm'

describe('emailProblem', () => {
  it('accepts a normal address', () => {
    expect(emailProblem(' ana@exemplo.com ')).toBeNull()
  })

  it('asks for an address', () => {
    expect(emailProblem('  ')).toBe('Informe o e-mail.')
  })

  it('refuses an address that is not complete', () => {
    expect(emailProblem('ana@exemplo')).toContain('não parece certo')
    expect(emailProblem('ana exemplo@a.com')).toContain('não parece certo')
  })
})

describe('phoneProblem', () => {
  it('accepts a phone with area code', () => {
    expect(phoneProblem('(85) 98765-4321')).toBeNull()
  })

  it('asks for the area code', () => {
    expect(phoneProblem('987654321')).toBe('Informe o celular com DDD.')
  })

  it('asks for a phone', () => {
    expect(phoneProblem('')).toBe('Informe o celular.')
  })
})
