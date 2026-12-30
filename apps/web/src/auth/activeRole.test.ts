import { describe, expect, it } from 'vitest'
import { pickActiveRole, readStoredRole, storeRole } from './activeRole'

describe('pickActiveRole', () => {
  it('uses the only role of a login with one', () => {
    expect(pickActiveRole(['teacher'], null)).toBe('teacher')
  })

  it('enters as administrator when the login has two roles and none was chosen', () => {
    expect(pickActiveRole(['owner', 'teacher'], null)).toBe('owner')
  })

  it('keeps the role the person chose while the login still holds it', () => {
    expect(pickActiveRole(['owner', 'teacher'], 'teacher')).toBe('teacher')
  })

  it('ignores a stored role the login no longer holds', () => {
    expect(pickActiveRole(['teacher'], 'owner')).toBe('teacher')
  })

  it('returns null for a login with no role', () => {
    expect(pickActiveRole([], null)).toBeNull()
  })
})

describe('stored role', () => {
  it('round-trips through the storage', () => {
    const data = new Map<string, string>()
    const storage = { getItem: (key: string) => data.get(key) ?? null, setItem: (key: string, value: string) => void data.set(key, value) }
    expect(readStoredRole(storage)).toBeNull()
    storeRole('teacher', storage)
    expect(readStoredRole(storage)).toBe('teacher')
  })
})
