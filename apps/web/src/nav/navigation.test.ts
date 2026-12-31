import { describe, expect, it } from 'vitest'
import { canOpen, firstRoute, roleLabel, visibleGroups } from './navigation'

describe('navigation', () => {
  it('shows the finance and school groups to the owner only', () => {
    expect(visibleGroups('owner').map((group) => group.title)).toEqual(['Hoje', 'Pessoas', 'Ensino', 'Financeiro', 'Escola'])
    expect(visibleGroups('teacher', ['students_view_own', 'own_payouts']).map((group) => group.title)).toEqual(['Hoje', 'Pessoas', 'Ensino', 'Financeiro'])
    expect(visibleGroups('teacher', []).map((group) => group.title)).toEqual(['Hoje', 'Ensino'])
    expect(visibleGroups(null)).toEqual([])
  })

  it('opens the first available screen, or the menu when none', () => {
    expect(firstRoute('owner')).toBe('/inicio')
    expect(firstRoute('teacher')).toBe('/inicio')
    expect(firstRoute(null)).toBe('/menu')
  })

  it('names the roles in Portuguese', () => {
    expect(roleLabel('owner')).toBe('Administrador')
    expect(roleLabel('teacher')).toBe('Professor')
  })

  it('lets the teacher open only the screens of the teacher', () => {
    expect(canOpen('teacher', '/alunos')).toBe(true)
    expect(canOpen('teacher', '/alunos/12')).toBe(true)
    expect(canOpen('teacher', '/mensalidades', [])).toBe(false)
    expect(canOpen('teacher', '/repasses', [])).toBe(false)
    expect(canOpen('teacher', '/escola', [])).toBe(false)
    expect(canOpen('teacher', '/professores', [])).toBe(false)
    expect(canOpen('teacher', '/menu')).toBe(true)
    expect(canOpen('owner', '/mensalidades')).toBe(true)
    expect(canOpen(null, '/alunos')).toBe(false)
  })
})

describe('profile', () => {
  it('opens Meu perfil to every role', () => {
    expect(canOpen('owner', '/perfil')).toBe(true)
    expect(canOpen('teacher', '/perfil')).toBe(true)
    expect(canOpen(null, '/perfil')).toBe(false)
  })
})

describe('teacher label', () => {
  it('calls the trial-class screen by its own name for a teacher', () => {
    const labels = (role: string) => visibleGroups(role).flatMap((group) => group.items.map((item) => item.label))
    expect(labels('teacher')).toContain('Aulas experimentais')
    expect(labels('teacher')).not.toContain('Interessados')
    expect(labels('owner')).toContain('Interessados')
  })
})

describe('teacher permissions', () => {
  const labels = (role: string, permissions: string[]) => visibleGroups(role, permissions).flatMap((group) => group.items.map((item) => item.label))

  it('shows only the screens the administrator released', () => {
    expect(labels('teacher', ['students_view_own', 'own_payouts'])).toEqual(['Início', 'Alunos', 'Aulas e agenda', 'Meus repasses'])
    expect(labels('teacher', [])).toEqual(['Início', 'Aulas e agenda'])
  })

  it('keeps the owner away from the teacher payouts and the teacher away from the permissions screen', () => {
    expect(labels('owner', [])).toContain('Permissões dos professores')
    expect(labels('owner', [])).not.toContain('Meus repasses')
    expect(labels('teacher', ['own_payouts'])).not.toContain('Permissões dos professores')
  })

  it('shows the invoices and the payouts of the school to a teacher only when released', () => {
    expect(labels('teacher', ['invoices_view'])).toEqual(['Início', 'Aulas e agenda', 'Mensalidades dos meus alunos'])
    expect(labels('teacher', ['payouts_view_others'])).toContain('Repasses dos professores')
    expect(labels('teacher', ['own_payouts'])).not.toContain('Repasses dos professores')
    expect(labels('owner', [])).toContain('Mensalidades')
    expect(canOpen('teacher', '/mensalidades', ['invoices_view'])).toBe(true)
    expect(canOpen('teacher', '/mensalidades', ['own_payouts'])).toBe(false)
    expect(canOpen('teacher', '/repasses', ['payouts_view_others'])).toBe(true)
  })

  it('shows the school data to a teacher only when released and never the catalog', () => {
    expect(labels('teacher', ['school_edit'])).not.toContain('Instrumentos, salas e planos')
    expect(labels('teacher', ['school_edit'])).toContain('Dados da escola')
    expect(labels('teacher', ['own_payouts'])).not.toContain('Dados da escola')
    expect(canOpen('teacher', '/catalogo', ['school_edit'])).toBe(false)
    expect(canOpen('owner', '/catalogo', [])).toBe(true)
    expect(canOpen('teacher', '/escola', [])).toBe(false)
    expect(canOpen('teacher', '/professores', ['school_edit'])).toBe(false)
    expect(canOpen('teacher', '/professores', ['teachers_manage'])).toBe(true)
    expect(labels('teacher', ['teachers_manage'])).toContain('Professores')
  })

  it('refuses a released screen only for the teacher who lacks it', () => {
    expect(canOpen('teacher', '/meus-repasses', ['own_payouts'])).toBe(true)
    expect(canOpen('teacher', '/meus-repasses', [])).toBe(false)
    expect(canOpen('teacher', '/alunos/3', ['students_view_own'])).toBe(true)
    expect(canOpen('teacher', '/alunos/3', ['trial_result'])).toBe(false)
    expect(canOpen('teacher', '/interessados', ['leads_manage'])).toBe(true)
    expect(canOpen('teacher', '/interessados', ['trial_result'])).toBe(true)
    expect(canOpen('teacher', '/interessados', ['own_payouts'])).toBe(false)
    expect(canOpen('teacher', '/permissoes', ['own_payouts'])).toBe(false)
    expect(canOpen('owner', '/permissoes', [])).toBe(true)
    expect(firstRoute('teacher', [])).toBe('/inicio')
  })
})
