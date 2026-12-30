import { describe, expect, it } from 'vitest'
import { canOpen, firstRoute, roleLabel, visibleGroups } from './navigation'

describe('navigation', () => {
  it('shows the finance and school groups to the owner only', () => {
    expect(visibleGroups('owner').map((group) => group.title)).toEqual(['Hoje', 'Pessoas', 'Ensino', 'Financeiro', 'Escola'])
    expect(visibleGroups('teacher').map((group) => group.title)).toEqual(['Hoje', 'Pessoas', 'Ensino'])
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
    expect(canOpen('teacher', '/mensalidades')).toBe(false)
    expect(canOpen('teacher', '/repasses')).toBe(false)
    expect(canOpen('teacher', '/escola')).toBe(false)
    expect(canOpen('teacher', '/professores')).toBe(false)
    expect(canOpen('teacher', '/menu')).toBe(true)
    expect(canOpen('owner', '/mensalidades')).toBe(true)
    expect(canOpen(null, '/alunos')).toBe(false)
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
