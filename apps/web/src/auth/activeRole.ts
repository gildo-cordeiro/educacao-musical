import { brand } from '../brand'

const STORAGE_KEY = `${brand.storageKeyPrefix}.activeRole`

export function pickActiveRole(held: string[], preferred: string | null): string | null {
  if (preferred && held.includes(preferred)) return preferred
  if (held.includes('owner')) return 'owner'
  return held[0] ?? null
}

export function readStoredRole(storage: Pick<Storage, 'getItem'> = localStorage): string | null {
  return storage.getItem(STORAGE_KEY)
}

export function storeRole(role: string, storage: Pick<Storage, 'setItem'> = localStorage): void {
  storage.setItem(STORAGE_KEY, role)
}
