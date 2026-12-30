import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { EnrollmentFormModal } from './EnrollmentFormModal'

const responses: Record<string, unknown> = {
  '/students': { students: [{ id: 1, name: 'Ana', active: true, birthDate: null, phone: null, instagram: null, specialNeeds: null, guardian: null }] },
  '/instruments': { instruments: [{ id: 2, name: 'Bateria', priceTier: 'drums' }] },
  '/plans': { plans: [{ id: 3, name: 'Plano 1x', classesPerWeek: 1, drumsPrice: 400, standardPrice: 280 }] },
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

vi.mock('../auth/AuthProvider', () => ({
  useAuth: () => ({ api: { get: async (path: string) => responses[path] } }),
}))

afterEach(cleanup)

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
})
