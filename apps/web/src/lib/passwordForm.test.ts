import { describe, expect, it } from 'vitest'
import { isPhoneLoginEmail, passwordProblem } from './passwordForm'

describe('passwordProblem', () => {
  it('asks for at least six characters', () => {
    expect(passwordProblem('12345', '12345')).toBe('Use pelo menos 6 caracteres.')
  })

  it('asks for equal passwords', () => {
    expect(passwordProblem('123456', '123457')).toBe('As senhas não são iguais.')
  })

  it('accepts a good password', () => {
    expect(passwordProblem('123456', '123456')).toBeNull()
  })
})

describe('isPhoneLoginEmail', () => {
  it('tells phone logins from e-mail logins', () => {
    expect(isPhoneLoginEmail('5585900000000@tel.invalid')).toBe(true)
    expect(isPhoneLoginEmail('gildo@exemplo.com')).toBe(false)
  })
})
