import { NavLink, Outlet } from 'react-router'
import { useAuth } from '../auth/AuthProvider'
import { visibleGroups } from '../nav/navigation'
import { AccountPanel } from './AccountPanel'
import { Logo } from './Logo'

const SIDE_LINK = 'flex min-h-11 items-center rounded-xl px-3 text-[15px] aria-[current=page]:bg-ink aria-[current=page]:font-semibold aria-[current=page]:text-background'
const TAB_LINK = 'flex min-h-15 flex-1 flex-col items-center justify-center gap-0.5 text-[11px] font-medium aria-[current=page]:font-semibold aria-[current=page]:underline'

export function AppShell() {
  const { activeRole } = useAuth()
  const groups = visibleGroups(activeRole)
  const tabs = groups.flatMap((group) => group.items)

  return (
    <div className="flex min-h-dvh flex-col md:flex-row">
      <aside className="hidden w-66 shrink-0 flex-col gap-5 border-r-[1.5px] border-ink bg-[#efe8d8] p-4 md:flex">
        <Logo size={36} />
        {groups.map((group) => (
          <nav key={group.title} aria-label={group.title} className="flex flex-col gap-0.5">
            <span className="px-3 pb-1.5 text-xs font-semibold uppercase tracking-widest text-muted-foreground">{group.title}</span>
            {group.items.map((item) => (
              <NavLink key={item.to} to={item.to} className={SIDE_LINK}>
                {item.label}
              </NavLink>
            ))}
          </nav>
        ))}
        <div className="mt-auto border-t border-ink/20 pt-3">
          <AccountPanel />
        </div>
      </aside>
      <header className="flex items-center justify-between px-5 py-4 md:hidden">
        <Logo size={30} />
      </header>
      <div className="flex-1 pb-20 md:px-12 md:py-9 md:pb-9">
        <Outlet />
      </div>
      <nav
        aria-label="Principal"
        className="fixed inset-x-0 bottom-0 flex border-t-[1.5px] border-ink bg-surface pb-2 md:hidden"
      >
        {tabs.map((item) => (
          <NavLink key={item.to} to={item.to} className={TAB_LINK}>
            {item.label}
          </NavLink>
        ))}
        <NavLink to="/menu" className={TAB_LINK}>
          Mais
        </NavLink>
      </nav>
    </div>
  )
}
