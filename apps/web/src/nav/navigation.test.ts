import { describe, expect, it } from 'vitest'
import { firstRoute, roleLabel, visibleGroups } from './navigation'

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
})
