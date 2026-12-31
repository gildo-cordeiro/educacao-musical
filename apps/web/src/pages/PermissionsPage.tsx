import { useCallback, useEffect, useMemo, useState } from 'react'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { ListSkeleton } from '../components/LoadingSkeletons'
import { Badge } from '../components/ui/badge'
import { Switch } from '../components/ui/switch'
import { PERMISSION_GROUPS, PERMISSIONS } from '../lib/permissions'
import { groupPermissions, PermissionsGateway, type TeacherPermission } from './permissionsGateway'

export function PermissionsPage() {
  const { api, profile } = useAuth()
  const gateway = useMemo(() => new PermissionsGateway(api), [api])
  const [permissions, setPermissions] = useState<TeacherPermission[] | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [saving, setSaving] = useState<string | null>(null)

  const load = useCallback(async () => {
    setError(null)
    try {
      setPermissions(await gateway.list())
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : 'Não foi possível carregar as permissões.')
    }
  }, [gateway])

  useEffect(() => {
    if (profile) void load()
  }, [profile, load])

  async function toggle(permission: TeacherPermission, enabled: boolean) {
    setError(null)
    setSaving(permission.key)
    setPermissions((current) => current?.map((item) => (item.key === permission.key ? { ...item, enabled } : item)) ?? null)
    try {
      setPermissions(await gateway.set(permission.key, enabled))
    } catch (failure) {
      setPermissions((current) => current?.map((item) => (item.key === permission.key ? { ...item, enabled: !enabled } : item)) ?? null)
      setError(failure instanceof ApiError ? failure.message : 'Não foi possível salvar. Verifique a internet.')
    }
    setSaving(null)
  }

  const released = permissions?.filter((permission) => permission.enabled).length ?? 0

  return (
    <main className="flex flex-col gap-5 px-5 md:px-0">
      <div className="flex flex-col gap-2">
        <h1 className="m-0 font-display text-4xl font-medium tracking-tight md:text-5xl">Permissões dos professores</h1>
        <p className="m-0 max-w-2xl text-base text-muted-foreground">
          Cada ação tem um interruptor, valendo para todos os professores. O que estiver desligado some do menu e das telas deles e fica bloqueado.
        </p>
      </div>
      {error && (
        <p role="alert" className="text-danger">
          {error}
        </p>
      )}
      {!error && permissions === null && <ListSkeleton />}
      {permissions && (
        <>
          <p role="status" className="m-0 text-[15px]">
            <b>
              {released} de {permissions.length} ações liberadas
            </b>
            <span className="text-muted-foreground"> · a mudança vale na próxima vez que o professor abrir o app ou atualizar a tela</span>
          </p>
          {groupPermissions(permissions).map(({ group, items }) => (
            <section key={group} aria-labelledby={`group-${group}`} className="rounded-[20px] border border-line shadow-card bg-surface px-5 pt-5 pb-2 md:px-6">
              <h2 id={`group-${group}`} className="m-0 mb-1.5 font-display text-2xl font-medium">
                {PERMISSION_GROUPS[group] ?? group}
              </h2>
              <ul className="m-0 list-none p-0">
                {items.map((permission) => {
                  const info = PERMISSIONS[permission.key]
                  const label = info?.label ?? permission.key
                  return (
                    <li key={permission.key} className="flex items-center gap-4 border-t border-line py-3.5">
                      <div className="min-w-0 flex-1">
                        <p className="m-0 text-base font-medium">
                          {label}
                          {info?.isNew && <Badge className="ml-2 align-middle">novo</Badge>}
                          {!permission.available && (
                            <Badge variant="neutral" className="ml-2 align-middle">
                              em breve
                            </Badge>
                          )}
                        </p>
                        {info?.hint && <p className="m-0 mt-0.5 text-sm text-muted-foreground">{info.hint}</p>}
                      </div>
                      <Switch
                        aria-label={label}
                        checked={permission.enabled}
                        disabled={!permission.available || saving === permission.key}
                        onCheckedChange={(checked) => void toggle(permission, checked)}
                      />
                    </li>
                  )
                })}
              </ul>
            </section>
          ))}
        </>
      )}
    </main>
  )
}
