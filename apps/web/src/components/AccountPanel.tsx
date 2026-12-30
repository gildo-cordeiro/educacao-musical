import { useState } from 'react'
import { useAuth } from '../auth/AuthProvider'
import { roleLabel } from '../nav/navigation'

export function AccountPanel() {
  const { profile, activeRole, setActiveRole, signOut } = useAuth()
  const [choosing, setChoosing] = useState(false)
  if (!profile) return null
  const canSwitch = profile.roles.length > 1

  return (
    <div className="flex flex-col gap-2">
      <div className="flex items-center gap-2.5">
        <div
          aria-hidden="true"
          className="flex size-10 items-center justify-center rounded-full bg-ink font-display text-lg text-background"
        >
          {profile.name.charAt(0).toUpperCase()}
        </div>
        <div className="min-w-0 flex-1">
          <div className="truncate text-sm font-semibold">{profile.name}</div>
          <div className="truncate text-[13px] text-muted-foreground">
            {roleLabel(activeRole)}
            {profile.schoolName ? ` · ${profile.schoolName}` : ''}
          </div>
        </div>
      </div>
      {canSwitch && (
        <button
          className="min-h-11 rounded-xl border-[1.5px] border-ink bg-primary px-3 text-left text-[15px] font-semibold"
          aria-expanded={choosing}
          onClick={() => setChoosing(!choosing)}
        >
          Trocar perfil
        </button>
      )}
      {canSwitch && choosing && (
        <ul className="flex flex-col gap-1" aria-label="Perfis">
          {profile.roles.map((role) => (
            <li key={role}>
              <button
                className="min-h-11 w-full rounded-xl border-[1.5px] border-ink px-3 text-left text-[15px] aria-pressed:bg-ink aria-pressed:text-background"
                aria-pressed={role === activeRole}
                onClick={() => {
                  setActiveRole(role)
                  setChoosing(false)
                }}
              >
                {roleLabel(role)}
              </button>
            </li>
          ))}
        </ul>
      )}
      <button className="min-h-11 rounded-xl px-3 text-left text-[15px] text-muted-foreground" onClick={() => void signOut()}>
        Sair
      </button>
    </div>
  )
}
