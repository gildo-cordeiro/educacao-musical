import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { EnrollmentFormModal } from './EnrollmentFormModal'
import type { Enrollment } from './enrollmentsGateway'

const responses: Record<string, unknown> = {
  '/students': { students: [{ id: 1, name: 'Ana', active: true, birthDate: null, phone: null, instagram: null, specialNeeds: null, guardian: null }] },
  '/instruments': { instruments: [{ id: 2, name: 'Bateria', priceTier: 'drums' }] },
  '/plans': {
    plans: [
      { id: 3, name: 'Plano 1x', classesPerWeek: 1, drumsPrice: 400, standardPrice: 280 },
      { id: 6, name: 'Plano 2x', classesPerWeek: 2, drumsPrice: 700, standardPrice: 500 },
    ],
  },
  '/teachers': { teachers: [{ id: 4, name: 'Rodrigo', active: true, instruments: [{ id: 2, name: 'Bateria' }] }] },
  '/slots': {
    slots: [
      {
        id: 5, teacherId: 4, teacherName: 'Rodrigo', roomId: 1, roomName: 'Sala 1', weekday: 2, startTime: '17:00:00',
        durationMin: 60, kind: 'individual', capacity: 1, active: true, students: [],
      },
    ],
  },
}

const auth = vi.hoisted(() => ({ role: 'owner' as 'owner' | 'teacher', granted: [] as string[] }))

vi.mock('../auth/AuthProvider', () => ({
  useAuth: () => ({
    api: { get: async (path: string) => responses[path] },
    activeRole: auth.role,
    profile: { name: 'Rodrigo', teacherId: auth.role === 'teacher' ? 4 : null },
    can: (permission: string) => auth.role === 'owner' || auth.granted.includes(permission),
  }),
}))

afterEach(() => {
  cleanup()
  auth.role = 'owner'
  auth.granted = []
})

describe('EnrollmentFormModal', () => {
  it('suggests the fee by instrument tier and sends the chosen slot', async () => {
    const onSubmit = vi.fn(async () => null)
    render(<EnrollmentFormModal onSubmit={onSubmit} onClose={() => {}} />)
    await screen.findByLabelText('Aluno *')
    fireEvent.change(screen.getByLabelText('Aluno *'), { target: { value: '1' } })
    fireEvent.change(screen.getByLabelText('Instrumento *'), { target: { value: '2' } })
    fireEvent.change(screen.getByLabelText('Professor *'), { target: { value: '4' } })
    fireEvent.change(screen.getByLabelText('Plano *'), { target: { value: '3' } })
    expect((screen.getByLabelText(/Mensalidade/) as HTMLInputElement).value).toBe('400,00')
    fireEvent.click(screen.getByLabelText('Ter 17:00 · Sala 1'))
    fireEvent.change(screen.getByLabelText('Início'), { target: { value: '2027-03-07' } })
    fireEvent.click(screen.getByText('Salvar'))
    await waitFor(() =>
      expect(onSubmit).toHaveBeenCalledWith({
        studentId: 1, instrumentId: 2, teacherId: 4, planId: 3, monthlyFee: 400, startDate: '2027-03-07',
        dueDay: 7, status: 'active', slotIds: [5],
      }),
    )
  })

  it('asks for as many slots as the plan has classes', async () => {
    const onSubmit = vi.fn(async () => null)
    render(<EnrollmentFormModal onSubmit={onSubmit} onClose={() => {}} />)
    await screen.findByLabelText('Aluno *')
    fireEvent.change(screen.getByLabelText('Aluno *'), { target: { value: '1' } })
    fireEvent.change(screen.getByLabelText('Instrumento *'), { target: { value: '2' } })
    fireEvent.change(screen.getByLabelText('Professor *'), { target: { value: '4' } })
    fireEvent.change(screen.getByLabelText('Plano *'), { target: { value: '3' } })
    fireEvent.click(screen.getByText('Salvar'))
    expect((await screen.findByRole('alert')).textContent).toBe('O plano tem 1 aula(s) por semana: escolha 1 horário(s).')
    expect(onSubmit).not.toHaveBeenCalled()
  })

  it('starts with the teacher and the slot clicked in the calendar', async () => {
    const onSubmit = vi.fn(async () => null)
    render(<EnrollmentFormModal slotPrefill={{ slotId: 5, teacherId: 4 }} onSubmit={onSubmit} onClose={() => {}} />)
    await screen.findByLabelText('Aluno *')
    expect((screen.getByLabelText('Professor *') as HTMLSelectElement).value).toBe('4')
    expect(screen.getByLabelText('Ter 17:00 · Sala 1').getAttribute('aria-checked')).toBe('true')
  })

  it('keeps the clicked teacher and slot when the chosen instrument is one they teach', async () => {
    render(<EnrollmentFormModal slotPrefill={{ slotId: 5, teacherId: 4 }} onSubmit={async () => null} onClose={() => {}} />)
    await screen.findByLabelText('Aluno *')
    fireEvent.change(screen.getByLabelText('Instrumento *'), { target: { value: '2' } })
    expect((screen.getByLabelText('Professor *') as HTMLSelectElement).value).toBe('4')
    expect(screen.getByLabelText('Ter 17:00 · Sala 1').getAttribute('aria-checked')).toBe('true')
  })

  const existing: Enrollment = {
    id: 9, studentId: 1, studentName: 'Ana', instrumentId: 2, instrumentName: 'Bateria', teacherId: 4, teacherName: 'Rodrigo',
    planId: 3, planName: 'Plano 1x', classesPerWeek: 1, monthlyFee: 350, startDate: '2027-02-01', dueDay: 5, status: 'active',
    slots: [{ id: 5, weekday: 2, startTime: '17:00:00', durationMin: 60, roomName: 'Sala 1' }],
  }

  it('opens an existing enrollment filled in, with the student locked, and saves the changes', async () => {
    const onSubmit = vi.fn(async () => null)
    render(<EnrollmentFormModal enrollment={existing} onSubmit={onSubmit} onClose={() => {}} />)
    await screen.findByText('Editar matrícula')
    await waitFor(() => expect((screen.getByLabelText('Aluno *') as HTMLSelectElement).value).toBe('1'))
    expect((screen.getByLabelText('Aluno *') as HTMLSelectElement).disabled).toBe(true)
    expect((screen.getByLabelText(/Mensalidade/) as HTMLInputElement).value).toBe('350,00')
    fireEvent.click(screen.getByLabelText('Ter 17:00 · Sala 1'))
    fireEvent.click(screen.getByLabelText('Ter 17:00 · Sala 1'))
    fireEvent.click(screen.getByRole('switch'))
    fireEvent.click(screen.getByText('Salvar'))
    await waitFor(() =>
      expect(onSubmit).toHaveBeenCalledWith({
        studentId: 1, instrumentId: 2, teacherId: 4, planId: 3, monthlyFee: 350, startDate: '2027-02-01',
        dueDay: 5, status: 'ended', slotIds: [5],
      }),
    )
  })

  it('warns when the fee differs from today\'s plan price and offers to use it', async () => {
    const onSubmit = vi.fn(async () => null)
    render(<EnrollmentFormModal enrollment={existing} onSubmit={onSubmit} onClose={() => {}} />)
    const note = await screen.findByRole('note')
    expect(note.textContent).toContain('Hoje o plano Plano 1x custa')
    expect(note.textContent).toContain('Esta matrícula está com')
    fireEvent.click(screen.getByRole('button', { name: /^Usar/ }))
    expect((screen.getByLabelText(/Mensalidade/) as HTMLInputElement).value).toBe('400,00')
    expect(screen.queryByRole('note')).toBeNull()
    fireEvent.click(screen.getByText('Salvar'))
    await waitFor(() => expect(onSubmit).toHaveBeenCalledWith(expect.objectContaining({ monthlyFee: 400 })))
  })

  it('shows no warning when the fee already matches the plan', async () => {
    render(<EnrollmentFormModal enrollment={{ ...existing, monthlyFee: 400 }} onSubmit={async () => null} onClose={() => {}} />)
    await screen.findByText('Editar matrícula')
    await waitFor(() => expect((screen.getByLabelText('Aluno *') as HTMLSelectElement).value).toBe('1'))
    expect(screen.queryByRole('note')).toBeNull()
  })

  it('follows the new plan price when the plan is changed on an existing enrollment', async () => {
    render(<EnrollmentFormModal enrollment={existing} onSubmit={async () => null} onClose={() => {}} />)
    await screen.findByText('Editar matrícula')
    await waitFor(() => expect((screen.getByLabelText('Aluno *') as HTMLSelectElement).value).toBe('1'))
    fireEvent.change(screen.getByLabelText('Plano *'), { target: { value: '6' } })
    expect((screen.getByLabelText(/Mensalidade/) as HTMLInputElement).value).toBe('700,00')
  })

  it('does not warn a teacher who cannot see the fee', async () => {
    auth.role = 'teacher'
    auth.granted = ['enrollments_manage']
    render(<EnrollmentFormModal enrollment={existing} onSubmit={async () => null} onClose={() => {}} />)
    await screen.findByText('Editar matrícula')
    expect(screen.queryByRole('note')).toBeNull()
  })

  it('deletes after confirming, and shows the refusal when the API says no', async () => {
    const onDelete = vi.fn(async () => 'Esta matrícula tem mensalidade paga e não pode ser excluída. Encerre a matrícula.')
    render(<EnrollmentFormModal enrollment={existing} onSubmit={async () => null} onDelete={onDelete} onClose={() => {}} />)
    await screen.findByText('Editar matrícula')
    fireEvent.click(screen.getByText('Excluir'))
    expect(await screen.findByText('Excluir matrícula')).toBeTruthy()
    fireEvent.click(screen.getAllByText('Excluir')[1]!)
    expect(await screen.findByText('Esta matrícula tem mensalidade paga e não pode ser excluída. Encerre a matrícula.')).toBeTruthy()
    expect(onDelete).toHaveBeenCalledWith(existing)
  })

  it('lets a teacher enroll with their own slots without seeing or typing the fee', async () => {
    auth.role = 'teacher'
    auth.granted = ['enrollments_manage']
    const onSubmit = vi.fn(async () => null)
    render(<EnrollmentFormModal onSubmit={onSubmit} onClose={() => {}} />)
    await screen.findByLabelText('Aluno *')
    expect(screen.queryByLabelText('Professor *')).toBeNull()
    expect(screen.queryByLabelText(/Mensalidade/)).toBeNull()
    expect(screen.queryByText('Matrícula ativa')).toBeNull()
    fireEvent.change(screen.getByLabelText('Aluno *'), { target: { value: '1' } })
    fireEvent.change(screen.getByLabelText('Instrumento *'), { target: { value: '2' } })
    fireEvent.change(screen.getByLabelText('Plano *'), { target: { value: '3' } })
    fireEvent.click(screen.getByLabelText('Ter 17:00 · Sala 1'))
    fireEvent.change(screen.getByLabelText('Início'), { target: { value: '2027-03-07' } })
    fireEvent.click(screen.getByText('Salvar'))
    await waitFor(() =>
      expect(onSubmit).toHaveBeenCalledWith({
        studentId: 1, instrumentId: 2, teacherId: 4, planId: 3, monthlyFee: 0, startDate: '2027-03-07',
        dueDay: 7, status: 'active', slotIds: [5],
      }),
    )
  })
})
