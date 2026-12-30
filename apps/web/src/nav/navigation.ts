export interface NavItem {
  label: string
  short?: string
  teacherLabel?: string
  to: string
  roles: string[]
}

export interface NavGroup {
  title: string
  items: NavItem[]
}

const GROUPS: NavGroup[] = [
  {
    title: 'Hoje',
    items: [{ label: 'Início', to: '/inicio', roles: ['owner', 'teacher'] }],
  },
  {
    title: 'Pessoas',
    items: [
      { label: 'Alunos', to: '/alunos', roles: ['owner', 'teacher'] },
      { label: 'Interessados', teacherLabel: 'Aulas experimentais', to: '/interessados', roles: ['owner', 'teacher'] },
      { label: 'Professores', to: '/professores', roles: ['owner'] },
    ],
  },
  {
    title: 'Ensino',
    items: [
      { label: 'Matrículas', to: '/matriculas', roles: ['owner', 'teacher'] },
      { label: 'Aulas e agenda', short: 'Aulas', to: '/aulas', roles: ['owner', 'teacher'] },
      { label: 'Instrumentos, salas e planos', to: '/catalogo', roles: ['owner'] },
    ],
  },
  {
    title: 'Financeiro',
    items: [
      { label: 'Mensalidades', to: '/mensalidades', roles: ['owner'] },
      { label: 'Repasses', to: '/repasses', roles: ['owner'] },
    ],
  },
  {
    title: 'Escola',
    items: [{ label: 'Dados da escola', to: '/escola', roles: ['owner'] }],
  },
]

export function visibleGroups(role: string | null, groups: NavGroup[] = GROUPS): NavGroup[] {
  if (!role) return []
  return groups
    .map((group) => ({
      ...group,
      items: group.items
        .filter((item) => item.roles.includes(role))
        .map((item) => (role === 'teacher' && item.teacherLabel ? { ...item, label: item.teacherLabel } : item)),
    }))
    .filter((group) => group.items.length > 0)
}

export function firstRoute(role: string | null, groups: NavGroup[] = GROUPS): string {
  return visibleGroups(role, groups)[0]?.items[0]?.to ?? '/menu'
}

export function canOpen(role: string | null, pathname: string, groups: NavGroup[] = GROUPS): boolean {
  if (!role) return false
  if (pathname === '/menu' || pathname.startsWith('/menu/')) return true
  return groups
    .flatMap((group) => group.items)
    .some((item) => (pathname === item.to || pathname.startsWith(`${item.to}/`)) && item.roles.includes(role))
}

const ROLE_LABEL: Record<string, string> = {
  owner: 'Administrador',
  teacher: 'Professor',
}

export function roleLabel(role: string | null): string {
  return (role && ROLE_LABEL[role]) || 'Perfil'
}
