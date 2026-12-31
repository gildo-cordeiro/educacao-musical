import { cleanup, render, screen } from '@testing-library/react'
import { MemoryRouter } from 'react-router'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { EnrollmentsPage } from './EnrollmentsPage'
import { StudentsPage } from './StudentsPage'

const auth = vi.hoisted(() => ({ value: {} as unknown }))
vi.mock('../auth/AuthProvider', () => ({ useAuth: () => auth.value }))

afterEach(cleanup)

const emptyApi = { get: async (path: string) => (path === '/students' ? { students: [] } : { enrollments: [] }) }

function show(page: React.ReactElement, role: 'owner' | 'teacher', url = '/', granted: string[] = []) {
  auth.value = { api: emptyApi, profile: { name: 'Rodrigo', roles: [role] }, activeRole: role, can: (permission: string) => role === 'owner' || granted.includes(permission) }
  render(<MemoryRouter initialEntries={[url]}>{page}</MemoryRouter>)
}

describe('registering as a teacher', () => {
  it('does not offer a new enrollment from the empty list', async () => {
    show(<EnrollmentsPage />, 'teacher')
    await screen.findByText('Nenhuma matrícula cadastrada')
    expect(screen.queryByText('Nova matrícula')).toBeNull()
  })

  it('does not open the enrollment form from a direct link', async () => {
    show(<EnrollmentsPage />, 'teacher', '/matriculas?novo=3&professor=4')
    await screen.findByText('Nenhuma matrícula cadastrada')
    expect(screen.queryByRole('dialog')).toBeNull()
    expect(screen.queryByText('Nova matrícula')).toBeNull()
  })

  it('does not offer a new student from the empty list', async () => {
    show(<StudentsPage />, 'teacher')
    await screen.findByText('Nenhum aluno cadastrado')
    expect(screen.queryByText('Novo aluno')).toBeNull()
  })

  it('offers a new student to a teacher who was allowed to manage students', async () => {
    show(<StudentsPage />, 'teacher', '/', ['students_manage'])
    await screen.findByText('Nenhum aluno cadastrado')
    expect(screen.getAllByText('Novo aluno').length).toBeGreaterThan(0)
  })

  it('still offers both to the administrator', async () => {
    show(<EnrollmentsPage />, 'owner')
    await screen.findByText('Nenhuma matrícula cadastrada')
    expect(screen.getAllByText('Nova matrícula').length).toBeGreaterThan(0)
    cleanup()
    show(<StudentsPage />, 'owner')
    await screen.findByText('Nenhum aluno cadastrado')
    expect(screen.getAllByText('Novo aluno').length).toBeGreaterThan(0)
  })
})
