import { GraduationCap, ShieldCheck, ChevronRight, type LucideIcon } from 'lucide-react'
import { useAuth } from '../auth/AuthProvider'
import { AUTH_LINK, AuthCard } from '../components/AuthCard'
import { roleLabel } from '../nav/navigation'

const ROLES: Record<string, { icon: LucideIcon; hint: string }> = {
  owner: { icon: ShieldCheck, hint: 'Toda a escola' },
  teacher: { icon: GraduationCap, hint: 'Suas aulas e seus alunos' },
}

export function ChooseProfilePage() {
  const { profile, setActiveRole, signOut } = useAuth()
  if (!profile) return null
  const firstName = profile.name.split(' ')[0]

  return (
    <AuthCard>
      <div className="flex flex-col gap-4 p-6">
        <div>
          <h2 className="m-0 font-display text-2xl font-medium">Com qual perfil você quer entrar?</h2>
          <p className="mt-2 mb-0 text-[14px] leading-snug text-muted-foreground">Você entrou como {firstName}. Pode trocar depois, pelo menu.</p>
        </div>
        <ul className="m-0 flex list-none flex-col gap-3 p-0" aria-label="Perfis">
          {profile.roles.map((role) => {
            const look = ROLES[role]
            const Icon = look?.icon ?? ShieldCheck
            return (
              <li key={role}>
                <button
                  type="button"
                  onClick={() => setActiveRole(role)}
                  className="flex min-h-20 w-full cursor-pointer items-center gap-4 rounded-2xl border border-line bg-surface p-4 text-left shadow-card transition-colors hover:bg-muted focus-visible:ring-2 focus-visible:ring-primary focus-visible:outline-none"
                >
                  <span aria-hidden="true" className="flex size-12 shrink-0 items-center justify-center rounded-full bg-primary text-ink">
                    <Icon size={24} strokeWidth={1.8} />
                  </span>
                  <span className="min-w-0 flex-1">
                    <span className="block font-display text-xl font-semibold">{roleLabel(role)}</span>
                    <span className="block text-[14px] text-muted-foreground">{look?.hint ?? ''}</span>
                  </span>
                  <ChevronRight aria-hidden="true" size={20} />
                </button>
              </li>
            )
          })}
        </ul>
        <button type="button" onClick={() => void signOut()} className={AUTH_LINK}>
          Sair
        </button>
      </div>
    </AuthCard>
  )
}
