import { useState } from 'react'
import { useAuth } from '../auth/AuthProvider'
import { roleLabel } from '../nav/navigation'
import { Button } from './ui/button'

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
        <Button className="justify-start px-3" aria-expanded={choosing} onClick={() => setChoosing(!choosing)}>
          Trocar perfil
        </Button>
      )}
      {canSwitch && choosing && (
        <ul className="flex flex-col gap-1" aria-label="Perfis">
          {profile.roles.map((role) => (
            <li key={role}>
              <Button
                variant="secondary"
                className="w-full justify-start px-3 font-normal aria-pressed:bg-ink aria-pressed:text-background"
                aria-pressed={role === activeRole}
                onClick={() => {
                  setActiveRole(role)
                  setChoosing(false)
                }}
              >
                {roleLabel(role)}
              </Button>
            </li>
          ))}
        </ul>
      )}
      <Button variant="ghost" className="justify-start px-3 font-normal text-muted-foreground no-underline" onClick={() => void signOut()}>
        Sair
      </Button>
    </div>
  )
}
