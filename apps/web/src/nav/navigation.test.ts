import { describe, expect, it } from 'vitest'
import { firstRoute, roleLabel, visibleGroups } from './navigation'

describe('navigation', () => {
  it('shows the finance group to the owner only', () => {
    expect(visibleGroups('owner').map((group) => group.title)).toEqual(['Financeiro'])
    expect(visibleGroups('teacher')).toEqual([])
    expect(visibleGroups(null)).toEqual([])
  })

  it('opens the first available screen, or the menu when none', () => {
    expect(firstRoute('owner')).toBe('/mensalidades')
    expect(firstRoute('teacher')).toBe('/menu')
  })

  it('names the roles in Portuguese', () => {
    expect(roleLabel('owner')).toBe('Administrador')
    expect(roleLabel('teacher')).toBe('Professor')
  })
})
