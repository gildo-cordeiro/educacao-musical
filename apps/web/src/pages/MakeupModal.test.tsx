import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import type { Lesson } from '../lib/lessons'
import type { MakeupRequest } from './lessonsGateway'
import { MakeupModal } from './MakeupModal'

afterEach(cleanup)

const row = { studentId: 11, studentName: 'Camila Rocha', status: 'absent_makeup' as const, note: null, makeup: null }
const lesson: Lesson = {
  id: 5,
  date: '2026-12-28',
  startTime: '15:00:00',
  durationMin: 50,
  status: 'scheduled',
  report: null,
  roomId: 2,
  roomName: 'Sala 2',
  teacherId: 1,
  teacherName: 'Rodrigo Mendes',
  makeupForDate: null, movedFromDate: null, movedToDate: null,
  attendance: [row],
}
const rooms = [
  { id: 1, name: 'Sala 1' },
  { id: 2, name: 'Sala 2' },
]

function open(onSubmit: (makeup: MakeupRequest) => Promise<string | null> = vi.fn(async () => null)) {
  render(<MakeupModal lesson={lesson} row={row} rooms={rooms} onSubmit={onSubmit} onClose={() => {}} />)
  return { onSubmit: onSubmit as ReturnType<typeof vi.fn> }
}

describe('MakeupModal', () => {
  it('asks for the date before saving', async () => {
    const { onSubmit } = open()
    fireEvent.click(screen.getByText('Salvar'))
    expect((await screen.findByRole('alert')).textContent).toBe('Informe a data, a hora e a sala da reposição.')
    expect(onSubmit).not.toHaveBeenCalled()
  })

  it('starts with the time and room of the missed lesson and sends the choice', async () => {
    const { onSubmit } = open()
    fireEvent.change(screen.getByLabelText('Data *'), { target: { value: '2027-01-05' } })
    fireEvent.click(screen.getByText('Salvar'))
    await waitFor(() => expect(onSubmit).toHaveBeenCalled())
    expect(onSubmit).toHaveBeenCalledWith({ studentId: 11, date: '2027-01-05', startTime: '15:00', roomId: 2 })
  })

  it('shows the reason the API refused', async () => {
    open(vi.fn(async () => 'O professor já tem aula nesse horário.'))
    fireEvent.change(screen.getByLabelText('Data *'), { target: { value: '2027-01-05' } })
    fireEvent.click(screen.getByText('Salvar'))
    expect((await screen.findByRole('alert')).textContent).toBe('O professor já tem aula nesse horário.')
  })
})
