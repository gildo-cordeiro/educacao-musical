import { cleanup, fireEvent, render, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { StudentHistory } from './StudentHistory'

const auth = vi.hoisted(() => ({ value: {} as unknown }))
vi.mock('../auth/AuthProvider', () => ({ useAuth: () => auth.value }))

afterEach(cleanup)

const lessons = {
  lessons: [
    { lessonId: 1, date: '2026-12-28', startTime: '16:00:00', lessonStatus: 'held', report: 'Treinou a escala de dó', teacherName: 'Rodrigo Mendes', attendance: 'present', note: null },
    { lessonId: 2, date: '2026-12-21', startTime: '16:00:00', lessonStatus: 'held', report: null, teacherName: 'Rodrigo Mendes', attendance: 'absent', note: 'Doente' },
  ],
}

const invoices = {
  invoices: [
    {
      id: 7,
      referenceMonth: '2026-12-01',
      dueDate: '2026-12-10',
      amount: 270,
      status: 'overdue',
      paidOn: null,
      paymentMethod: null,
      schoolNet: null,
      studentName: 'Marina Costa',
      studentPhone: '85988887777',
      guardianName: null,
      guardianPhone: null,
      instrumentName: 'Violão',
    },
  ],
}

function show(isOwner: boolean) {
  const get = vi.fn(async (path: string) => (path.endsWith('/lessons') ? lessons : invoices))
  auth.value = { api: { get } }
  render(<StudentHistory studentId={4} showInvoices={isOwner} canRemind={isOwner} />)
  return get
}

describe('StudentHistory', () => {
  it('lists the lessons with the outcome and the report, and the invoices with a reminder, for the owner', async () => {
    const get = show(true)
    expect(await screen.findByText('Treinou a escala de dó')).toBeTruthy()
    expect(screen.getByText('Presente')).toBeTruthy()
    expect(screen.getByText('Faltou')).toBeTruthy()
    expect(screen.getByText('Doente')).toBeTruthy()
    fireEvent.mouseDown(screen.getByRole('tab', { name: 'Mensalidades' }), { button: 0 })
    expect(await screen.findByText('12/2026 · Violão')).toBeTruthy()
    const reminder = screen.getByRole('link', { name: 'Lembrar Marina Costa pelo WhatsApp' })
    expect(reminder.getAttribute('href')).toContain('https://wa.me/5585988887777?text=')
    expect(get).toHaveBeenCalledWith('/students/4/invoices')
  })

  it('gives a teacher only the lessons, and never asks for the invoices', async () => {
    const get = show(false)
    await screen.findByText('Treinou a escala de dó')
    expect(screen.queryByRole('tab', { name: 'Mensalidades' })).toBeNull()
    expect(get).not.toHaveBeenCalledWith('/students/4/invoices')
  })

  it('shows the invoices to a teacher the administrator released, without the reminder', async () => {
    auth.value = { api: { get: vi.fn(async (path: string) => (path.endsWith('/lessons') ? lessons : invoices)) } }
    render(<StudentHistory studentId={4} showInvoices canRemind={false} />)
    await screen.findByText('Treinou a escala de dó')
    fireEvent.mouseDown(screen.getByRole('tab', { name: 'Mensalidades' }), { button: 0 })
    expect(await screen.findByText('12/2026 · Violão')).toBeTruthy()
    expect(screen.queryByRole('link', { name: 'Lembrar Marina Costa pelo WhatsApp' })).toBeNull()
  })

  it('says so when the student has no lessons yet', async () => {
    auth.value = { api: { get: async () => ({ lessons: [], invoices: [] }) } }
    render(<StudentHistory studentId={4} showInvoices={false} canRemind={false} />)
    expect(await screen.findByText('Nenhuma aula registrada')).toBeTruthy()
  })
})
