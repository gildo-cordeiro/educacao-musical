import { describe, expect, it } from 'vitest'
import { nameProblem } from './personName'

describe('nameProblem', () => {
  it('accepts a normal name, trimmed', () => {
    expect(nameProblem('  Rodrigo Mendes ')).toBeNull()
    expect(nameProblem('a'.repeat(60))).toBeNull()
  })

  it('refuses blank and too long names with the app messages', () => {
    expect(nameProblem('   ')).toBe('Informe seu nome.')
    expect(nameProblem('a'.repeat(61))).toBe('Use no máximo 60 letras no nome.')
  })
})
