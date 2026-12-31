import type { ApiClient } from '../api/apiClient'

export interface TeacherPermission {
  key: string
  group: string
  enabled: boolean
  available: boolean
}

export function groupPermissions(permissions: TeacherPermission[]): { group: string; items: TeacherPermission[] }[] {
  const groups: { group: string; items: TeacherPermission[] }[] = []
  for (const permission of permissions) {
    const last = groups[groups.length - 1]
    if (last && last.group === permission.group) last.items.push(permission)
    else groups.push({ group: permission.group, items: [permission] })
  }
  return groups
}

export class PermissionsGateway {
  constructor(private readonly api: ApiClient) {}

  async list(): Promise<TeacherPermission[]> {
    const response = await this.api.get<{ permissions: TeacherPermission[] }>('/permissions/teachers')
    return response.permissions
  }

  async set(key: string, enabled: boolean): Promise<TeacherPermission[]> {
    const response = await this.api.put<{ permissions: TeacherPermission[] }>(`/permissions/teachers/${key}`, { enabled })
    return response.permissions
  }
}
