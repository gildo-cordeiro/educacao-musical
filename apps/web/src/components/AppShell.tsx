import { CalendarDays, Ellipsis } from 'lucide-react'
import { Link, Navigate, NavLink, Outlet, useLocation } from 'react-router'
import { useAuth } from '../auth/AuthProvider'
import { NAV_ICONS } from '../nav/icons'
import { canOpen, firstRoute, visibleGroups } from '../nav/navigation'
import { AccountPanel } from './AccountPanel'
import { Logo, LogoCompact } from './Logo'

const SIDE_LINK =
  'flex min-h-10 cursor-pointer items-center gap-3 rounded-xl px-3 py-1.5 text-[15px] leading-snug font-medium transition-[background-color,translate] hover:translate-x-0.5 hover:bg-white/10 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary aria-[current=page]:bg-primary aria-[current=page]:font-semibold aria-[current=page]:text-ink aria-[current=page]:hover:bg-primary'
const TAB_LINK = 'group flex min-h-15 min-w-0 flex-1 px-0.5 flex-col items-center justify-center gap-0.5 text-[10.5px] font-medium aria-[current=page]:font-semibold'
const TAB_PILL = 'flex h-7.5 w-13 items-center justify-center rounded-full border border-transparent group-aria-[current=page]:bg-primary'

const TAB_ORDER = ['/inicio', '/mensalidades', '/alunos', '/aulas']

export function AppShell() {
  const { activeRole, profile, profileError } = useAuth()
  const { pathname } = useLocation()
  const permissions = profile?.permissions ?? []
  const groups = visibleGroups(activeRole, permissions)
  const tabs = groups
    .flatMap((group) => group.items)
    .filter((item) => TAB_ORDER.includes(item.to))
    .sort((a, b) => TAB_ORDER.indexOf(a.to) - TAB_ORDER.indexOf(b.to))
  const moreActive = !tabs.some((item) => pathname.startsWith(item.to))

  if (activeRole && !canOpen(activeRole, pathname, permissions)) return <Navigate to={firstRoute(activeRole, permissions)} replace />

  return (
    <div className="flex min-h-dvh flex-col md:flex-row">
      <aside className="hidden w-66 shrink-0 flex-col md:sticky md:top-0 md:h-dvh md:self-start gap-4 border-r-[1.5px] border-sidebar-border bg-sidebar p-4 text-sidebar-foreground md:flex">
        <Logo className="w-full shrink-0 rounded-xl" />
        <div className="scrollbar-none flex min-h-0 flex-1 flex-col gap-4 overflow-y-auto">
          {groups.map((group) => (
            <nav key={group.title} aria-label={group.title} className="flex flex-col gap-0.5">
              <span className="px-3 pb-1 text-[11px] font-medium uppercase tracking-[0.14em] text-sidebar-muted select-none">{group.title}</span>
              {group.items.map((item) => {
                const Icon = NAV_ICONS[item.to] ?? CalendarDays
                return (
                  <NavLink key={item.to} to={item.to} className={SIDE_LINK}>
                    <Icon size={19} strokeWidth={1.8} aria-hidden="true" />
                    {item.label}
                  </NavLink>
                )
              })}
            </nav>
          ))}
        </div>
        <div className="shrink-0 border-t border-white/15 pt-3">
          <AccountPanel />
        </div>
      </aside>
      <header className="flex items-center justify-between bg-sidebar px-5 py-3 md:hidden">
        <LogoCompact />
        {profile && (
          <Link
            to="/menu"
            aria-label="Conta"
            className="flex size-10 items-center justify-center rounded-full bg-primary font-display text-lg text-ink"
          >
            {profile.name.charAt(0).toUpperCase()}
          </Link>
        )}
      </header>
      <div className="flex-1 pt-5 pb-20 md:px-12 md:py-9 md:pb-9">
        {(activeRole || profileError) && (
          <div key={`${activeRole}:${pathname}`} className="page-enter">
            <Outlet />
          </div>
        )}
      </div>
      <nav
        aria-label="Principal"
        className="fixed inset-x-0 bottom-0 flex border-t border-line bg-surface pb-2 md:hidden"
      >
        {tabs.map((item) => {
          const Icon = NAV_ICONS[item.to] ?? CalendarDays
          return (
            <NavLink key={item.to} to={item.to} className={TAB_LINK}>
              <span className={TAB_PILL}>
                <Icon size={22} strokeWidth={1.8} aria-hidden="true" />
              </span>
              {item.short ?? item.label}
            </NavLink>
          )
        })}
        <NavLink to="/menu" className={TAB_LINK} aria-current={moreActive ? 'page' : undefined}>
          <span className={TAB_PILL}>
            <Ellipsis size={22} strokeWidth={1.8} aria-hidden="true" />
          </span>
          Mais
        </NavLink>
      </nav>
    </div>
  )
}
