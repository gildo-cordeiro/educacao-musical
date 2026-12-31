import type { Profile } from './AuthProvider'

export type ProfileStore = Pick<Storage, 'getItem' | 'setItem' | 'removeItem'>

export function readCachedProfile(key: string, userId: string, store: ProfileStore = localStorage): Profile | null {
  try {
    const stored = store.getItem(key)
    if (!stored) return null
    const parsed = JSON.parse(stored) as { userId?: unknown; profile?: Profile }
    return parsed.userId === userId && parsed.profile ? { ...parsed.profile, permissions: parsed.profile.permissions ?? [] } : null
  } catch {
    return null
  }
}

export function storeProfile(key: string, userId: string, profile: Profile | null, store: ProfileStore = localStorage): void {
  try {
    if (profile) store.setItem(key, JSON.stringify({ userId, profile }))
    else store.removeItem(key)
  } catch {
    return
  }
}
