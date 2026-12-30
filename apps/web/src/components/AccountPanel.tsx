import { CheckIcon } from 'lucide-react'
import { useState } from 'react'
import { useAuth } from '../auth/AuthProvider'
import { roleLabel } from '../nav/navigation'
import { Modal } from './Modal'
import { RenameModal } from './RenameModal'
import { usePushNotifications } from './usePushNotifications'
import { Badge } from './ui/badge'
import { Button } from './ui/button'
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuLabel,
  DropdownMenuSub,
  DropdownMenuSubContent,
  DropdownMenuSubTrigger,
  DropdownMenuTrigger,
} from './ui/dropdown-menu'

function Avatar({ name, size }: { name: string; size: 'md' | 'lg' }) {
  return (
    <div
      aria-hidden="true"
      className={`flex shrink-0 items-center justify-center rounded-full bg-primary font-display text-ink ${size === 'lg' ? 'size-12 text-[22px]' : 'size-10 text-lg'}`}
    >
      {name.charAt(0).toUpperCase()}
    </div>
  )
}

export function AccountPanel({ variant = 'menu' }: { variant?: 'menu' | 'card' }) {
  const { profile, activeRole, setActiveRole, renameSelf, signOut } = useAuth()
  const [choosing, setChoosing] = useState(false)
  const [renaming, setRenaming] = useState(false)
  const push = usePushNotifications()
  if (!profile) return null
  const canSwitch = profile.roles.length > 1
  const roleLine = `${roleLabel(activeRole)}${profile.schoolName ? ` · ${profile.schoolName}` : ''}`

  const renameModal = renaming && (
    <RenameModal
      current={profile.name}
      onClose={() => setRenaming(false)}
      onSave={async (name) => {
        const failure = await renameSelf(name)
        if (!failure) setRenaming(false)
        return failure
      }}
    />
  )

  if (variant === 'card') {
    return (
      <div className="flex flex-col gap-3">
        <div className="flex items-center gap-3">
          <Avatar name={profile.name} size="lg" />
          <div className="min-w-0 flex-1">
            <div className="truncate text-[17px] font-semibold">{profile.name}</div>
            <Badge variant="warning" className="mt-1 px-2.5 py-1 text-xs">
              {roleLabel(activeRole)}
            </Badge>
          </div>
        </div>
        <Button variant="outline" onClick={() => setRenaming(true)}>
          Mudar meu nome
        </Button>
        {canSwitch && (
          <Button className="w-full" aria-expanded={choosing} onClick={() => setChoosing(!choosing)}>
            Trocar perfil
          </Button>
        )}
        {canSwitch && choosing && (
          <Modal title="Trocar perfil" onClose={() => setChoosing(false)}>
            <ul className="m-0 flex list-none flex-col gap-2 p-0" aria-label="Perfis">
              {profile.roles.map((role) => (
                <li key={role}>
                  <Button
                    variant="secondary"
                    className="w-full justify-between px-4 font-normal aria-pressed:bg-ink aria-pressed:text-background"
                    aria-pressed={role === activeRole}
                    onClick={() => {
                      setActiveRole(role)
                      setChoosing(false)
                    }}
                  >
                    {roleLabel(role)}
                    {role === activeRole && <CheckIcon aria-label="Perfil atual" />}
                  </Button>
                </li>
              ))}
            </ul>
          </Modal>
        )}
        {push.state === 'on' && (
          <Button variant="outline" disabled={push.busy} onClick={() => void push.disable()}>
            Desativar avisos
          </Button>
        )}
        <Button variant="outline" onClick={() => void signOut()}>
          Sair
        </Button>
        {renameModal}
      </div>
    )
  }

  return (
    <>
    <DropdownMenu>
      <DropdownMenuTrigger asChild>
        <button
          className="flex w-full cursor-pointer items-center gap-2.5 rounded-xl p-3 text-left text-sidebar-foreground outline-none hover:bg-white/10 focus-visible:ring-2 focus-visible:ring-primary"
          aria-label="Conta"
        >
          <Avatar name={profile.name} size="md" />
          <span className="min-w-0 flex-1">
            <span className="block truncate text-sm font-semibold">{profile.name}</span>
            <span className="block truncate text-[13px] text-sidebar-muted">{roleLine}</span>
          </span>
        </button>
      </DropdownMenuTrigger>
      <DropdownMenuContent side="top" align="start" className="w-72 overflow-hidden rounded-2xl border border-line shadow-card bg-card p-0">
        <DropdownMenuLabel className="border-b border-line px-3.5 pt-3 pb-2.5 font-normal">
          <span className="block text-xs font-semibold tracking-widest text-muted-foreground uppercase">Perfil atual</span>
          <span className="mt-1.5 block font-semibold">{roleLine}</span>
        </DropdownMenuLabel>
        {canSwitch && (
          <DropdownMenuSub>
            <DropdownMenuSubTrigger className="min-h-12 rounded-none bg-primary px-3.5 text-[15px] font-semibold focus:bg-primary/85 data-[state=open]:bg-primary/85">
              Trocar perfil
            </DropdownMenuSubTrigger>
            <DropdownMenuSubContent className="w-56 rounded-2xl border border-line shadow-card bg-card p-1">
              {profile.roles.map((role) => (
                <DropdownMenuItem key={role} className="min-h-11 text-[15px]" onSelect={() => setActiveRole(role)}>
                  {roleLabel(role)}
                  {role === activeRole && <CheckIcon className="ml-auto" aria-label="Perfil atual" />}
                </DropdownMenuItem>
              ))}
            </DropdownMenuSubContent>
          </DropdownMenuSub>
        )}
        <DropdownMenuItem className="min-h-12 rounded-none px-3.5 text-[15px] font-medium" onSelect={() => setRenaming(true)}>
          Mudar meu nome
        </DropdownMenuItem>
        {push.state === 'on' && (
          <DropdownMenuItem className="min-h-12 rounded-none px-3.5 text-[15px] font-medium" disabled={push.busy} onSelect={() => void push.disable()}>
            Desativar avisos
          </DropdownMenuItem>
        )}
        <DropdownMenuItem className="min-h-12 rounded-none px-3.5 text-[15px] font-medium" onSelect={() => void signOut()}>
          Sair
        </DropdownMenuItem>
      </DropdownMenuContent>
    </DropdownMenu>
    {renameModal}
    </>
  )
}
