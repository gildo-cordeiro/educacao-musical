import { describe, expect, it } from 'vitest'
import type { Profile } from './AuthProvider'
import { readCachedProfile, storeProfile, type ProfileStore } from './profileStorage'

function memoryStore(): ProfileStore & { data: Map<string, string> } {
  const data = new Map<string, string>()
  return {
    data,
    getItem: (key) => data.get(key) ?? null,
    setItem: (key, value) => void data.set(key, value),
    removeItem: (key) => void data.delete(key),
  }
}

const profile: Profile = { id: 'p1', name: 'Gildo', roles: ['owner'], role: 'owner', schoolId: '1', schoolName: 'Escola', permissions: [] }

describe('profile storage', () => {
  it('gives back the profile of the same login', () => {
    const store = memoryStore()
    storeProfile('k', 'user-1', profile, store)
    expect(readCachedProfile('k', 'user-1', store)).toEqual(profile)
  })

  it('ignores the profile kept for another login', () => {
    const store = memoryStore()
    storeProfile('k', 'user-1', profile, store)
    expect(readCachedProfile('k', 'user-2', store)).toBeNull()
  })

  it('treats unreadable content as no profile', () => {
    const store = memoryStore()
    store.setItem('k', '{not json')
    expect(readCachedProfile('k', 'user-1', store)).toBeNull()
    store.setItem('k', JSON.stringify({ userId: 'user-1' }))
    expect(readCachedProfile('k', 'user-1', store)).toBeNull()
  })

  it('removes the profile when asked to store none', () => {
    const store = memoryStore()
    storeProfile('k', 'user-1', profile, store)
    storeProfile('k', 'user-1', null, store)
    expect(store.data.has('k')).toBe(false)
  })
})
