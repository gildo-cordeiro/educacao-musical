export interface NavItem {
  label: string
  short?: string
  teacherLabel?: string
  to: string
  roles: string[]
  permission?: string | string[]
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
      { label: 'Alunos', to: '/alunos', roles: ['owner', 'teacher'], permission: 'students_view_own' },
      { label: 'Interessados', teacherLabel: 'Aulas experimentais', to: '/interessados', roles: ['owner', 'teacher'], permission: ['trial_result', 'leads_manage'] },
      { label: 'Professores', to: '/professores', roles: ['owner', 'teacher'], permission: 'teachers_manage' },
    ],
  },
  {
    title: 'Ensino',
    items: [
      { label: 'Matrículas', to: '/matriculas', roles: ['owner', 'teacher'], permission: 'enrollments_view_own' },
      { label: 'Aulas e agenda', short: 'Aulas', to: '/aulas', roles: ['owner', 'teacher'] },
      { label: 'Instrumentos, salas e planos', to: '/catalogo', roles: ['owner', 'teacher'], permission: 'catalog_manage' },
    ],
  },
  {
    title: 'Financeiro',
    items: [
      { label: 'Mensalidades', short: 'Mensalidades', teacherLabel: 'Mensalidades dos meus alunos', to: '/mensalidades', roles: ['owner', 'teacher'], permission: 'invoices_view' },
      { label: 'Repasses', teacherLabel: 'Repasses dos professores', to: '/repasses', roles: ['owner', 'teacher'], permission: 'payouts_view_others' },
      { label: 'Meus repasses', to: '/meus-repasses', roles: ['teacher'], permission: 'own_payouts' },
    ],
  },
  {
    title: 'Escola',
    items: [
      { label: 'Dados da escola', to: '/escola', roles: ['owner', 'teacher'], permission: 'school_edit' },
      { label: 'Permissões dos professores', to: '/permissoes', roles: ['owner'] },
    ],
  },
]

function allowed(item: NavItem, role: string, permissions: string[] | null): boolean {
  if (!item.roles.includes(role)) return false
  if (role === 'owner' || !item.permission || permissions === null) return true
  const needed = Array.isArray(item.permission) ? item.permission : [item.permission]
  return needed.some((permission) => permissions.includes(permission))
}

export function visibleGroups(role: string | null, permissions: string[] | null = null, groups: NavGroup[] = GROUPS): NavGroup[] {
  if (!role) return []
  return groups
    .map((group) => ({
      ...group,
      items: group.items
        .filter((item) => allowed(item, role, permissions))
        .map((item) => (role === 'teacher' && item.teacherLabel ? { ...item, label: item.teacherLabel } : item)),
    }))
    .filter((group) => group.items.length > 0)
}

export function firstRoute(role: string | null, permissions: string[] | null = null, groups: NavGroup[] = GROUPS): string {
  return visibleGroups(role, permissions, groups)[0]?.items[0]?.to ?? '/menu'
}

export function canOpen(role: string | null, pathname: string, permissions: string[] | null = null, groups: NavGroup[] = GROUPS): boolean {
  if (!role) return false
  if (pathname === '/menu' || pathname.startsWith('/menu/')) return true
  return groups
    .flatMap((group) => group.items)
    .some((item) => (pathname === item.to || pathname.startsWith(`${item.to}/`)) && allowed(item, role, permissions))
}

const ROLE_LABEL: Record<string, string> = {
  owner: 'Administrador',
  teacher: 'Professor',
}

export function roleLabel(role: string | null): string {
  return (role && ROLE_LABEL[role]) || 'Perfil'
}
