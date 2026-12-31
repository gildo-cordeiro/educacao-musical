import { Link } from 'react-router'
import { useAuth } from '../auth/AuthProvider'
import { Icon } from '../components/Icon'
import { AccountPanel } from '../components/AccountPanel'
import { visibleGroups } from '../nav/navigation'

export function MenuPage() {
  const { activeRole, profile, profileError } = useAuth()
  const groups = visibleGroups(activeRole, profile?.permissions ?? [])

  return (
    <main className="flex flex-col gap-3.5 px-5 md:px-0">
      <h1 className="m-0 font-display text-4xl font-medium tracking-tight">Menu</h1>
      <section className="rounded-2xl border border-line shadow-card bg-surface p-3.5 md:hidden">
        <AccountPanel variant="card" />
      </section>
      {profileError && (
        <p role="alert" className="text-danger">
          {profileError}
        </p>
      )}
      {groups.length === 0 && !profileError && (
        <p className="text-muted-foreground">As telas do seu perfil ainda estão sendo construídas.</p>
      )}
      {groups.map((group) => (
        <section key={group.title} className="flex flex-col gap-1.5">
          <h2 className="m-0 text-xs font-semibold uppercase tracking-widest text-muted-foreground">{group.title}</h2>
          <ul className="m-0 list-none overflow-hidden rounded-2xl border border-line shadow-card bg-surface p-0">
            {group.items.map((item) => (
              <li key={item.to} className="border-t border-line first:border-t-0">
                <Link to={item.to} className="flex min-h-12 items-center justify-between px-4 text-[15px] font-medium">
                  {item.label}
                  <Icon name="next" size={16} />
                </Link>
              </li>
            ))}
          </ul>
        </section>
      ))}
    </main>
  )
}
