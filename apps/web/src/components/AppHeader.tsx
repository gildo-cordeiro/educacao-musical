import { NavLink } from 'react-router'
import { useAuth } from '../auth/AuthProvider'
import { Logo } from './Logo'

const LINKS = [
  { to: '/mensalidades', label: 'Mensalidades' },
  { to: '/repasses', label: 'Repasses' },
]

export function AppHeader() {
  const { signOut } = useAuth()
  return (
    <header className="flex flex-col gap-3">
      <div className="flex items-center justify-between">
        <Logo size={32} />
        <button className="text-muted underline" onClick={() => void signOut()}>
          Sair
        </button>
      </div>
      <nav aria-label="Seções" className="flex gap-4">
        {LINKS.map((link) => (
          <NavLink
            key={link.to}
            to={link.to}
            className={({ isActive }) => (isActive ? 'font-semibold underline underline-offset-4' : 'text-muted')}
          >
            {link.label}
          </NavLink>
        ))}
      </nav>
    </header>
  )
}
