import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import type { Lesson } from '../lib/lessons'
import type { MoveRequest } from './lessonsGateway'
import { MoveLessonModal } from './MoveLessonModal'

afterEach(cleanup)

const lesson: Lesson = {
  id: 5,
  date: '2099-01-05',
  startTime: '16:00:00',
  durationMin: 60,
  status: 'scheduled',
  report: null,
  roomId: 2,
  roomName: 'Sala 2',
  teacherId: 1,
  teacherName: 'Rodrigo Mendes',
  makeupForDate: null,
  movedFromDate: null,
  movedToDate: null,
  attendance: [{ studentId: 11, studentName: 'Camila Rocha', status: null, note: null, makeup: null }],
}
const rooms = [
  { id: 1, name: 'Sala 1' },
  { id: 2, name: 'Sala 2' },
]

function open(onSubmit: (request: MoveRequest) => Promise<string | null> = vi.fn(async () => null)) {
  render(<MoveLessonModal lesson={lesson} rooms={rooms} onSubmit={onSubmit} onClose={() => {}} />)
  return onSubmit as ReturnType<typeof vi.fn>
}

describe('MoveLessonModal', () => {
  it('starts with the current day, time and room and only allows moving after a change', () => {
    open()
    expect((screen.getByLabelText('Nova data *') as HTMLInputElement).value).toBe('2099-01-05')
    expect((screen.getByLabelText('Início *') as HTMLInputElement).value).toBe('16:00')
    expect((screen.getByRole('button', { name: 'Mover aula' }) as HTMLButtonElement).disabled).toBe(true)
  })

  it('sends the new day, time and room', async () => {
    const onSubmit = open()
    fireEvent.change(screen.getByLabelText('Nova data *'), { target: { value: '2099-01-06' } })
    fireEvent.change(screen.getByLabelText('Início *'), { target: { value: '17:30' } })
    fireEvent.change(screen.getByLabelText('Sala *'), { target: { value: '1' } })
    fireEvent.click(screen.getByRole('button', { name: 'Mover aula' }))
    await waitFor(() => expect(onSubmit).toHaveBeenCalled())
    expect(onSubmit).toHaveBeenCalledWith({ date: '2099-01-06', startTime: '17:30', roomId: 1 })
  })

  it('shows the reason the API refused and keeps the form open', async () => {
    open(vi.fn(async () => 'O professor já tem aula nesse horário.'))
    fireEvent.change(screen.getByLabelText('Início *'), { target: { value: '17:00' } })
    fireEvent.click(screen.getByRole('button', { name: 'Mover aula' }))
    expect((await screen.findByRole('alert')).textContent).toBe('O professor já tem aula nesse horário.')
  })
})
