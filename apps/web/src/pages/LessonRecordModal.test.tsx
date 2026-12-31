import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import type { Lesson } from '../lib/lessons'
import { LessonRecordModal } from './LessonRecordModal'

afterEach(cleanup)

const lesson: Lesson = {
  id: 5,
  date: '2026-12-28',
  startTime: '15:00:00',
  durationMin: 50,
  status: 'scheduled',
  report: null,
  roomId: 1,
  roomName: 'Sala 1',
  teacherId: 1,
  teacherName: 'Rodrigo Mendes',
  makeupForDate: null, movedFromDate: null, movedToDate: null,
  attendance: [
    { studentId: 10, studentName: 'Bruno Alves', status: null, note: null, makeup: null },
    { studentId: 11, studentName: 'Camila Rocha', status: 'absent_makeup', note: null, makeup: null },
  ],
}

function open(current: Lesson = lesson, today = '2026-12-30') {
  const onSave = vi.fn(async () => null)
  const onCancelLesson = vi.fn(async () => null)
  const onMakeup = vi.fn()
  const onUnmakeup = vi.fn(async () => null)
  render(
    <LessonRecordModal
      lesson={current}
      holiday={undefined}
      today={today}
      isOwner
      onSave={onSave}
      onCancelLesson={onCancelLesson}
      onMakeup={onMakeup}
      onUnmakeup={onUnmakeup}
      onClose={() => {}}
    />,
  )
  return { onSave, onCancelLesson, onMakeup, onUnmakeup }
}

describe('LessonRecordModal', () => {
  it('sends the attendance and the report', async () => {
    const { onSave } = open()
    fireEvent.click(screen.getAllByRole('button', { name: 'Presente' })[0] as HTMLElement)
    fireEvent.change(screen.getByLabelText('Observação de Bruno Alves'), { target: { value: 'Chegou cedo' } })
    fireEvent.change(screen.getByLabelText('Relatório da aula'), { target: { value: 'Escalas' } })
    fireEvent.click(screen.getByText('Salvar'))
    await waitFor(() => expect(onSave).toHaveBeenCalled())
    expect(onSave).toHaveBeenCalledWith('Escalas', [
      { studentId: 10, status: 'present', note: 'Chegou cedo' },
      { studentId: 11, status: 'absent_makeup', note: null },
    ])
  })

  it('offers the makeup only for a saved missed lesson', () => {
    const { onMakeup } = open()
    fireEvent.click(screen.getByRole('button', { name: 'Agendar reposição' }))
    expect(onMakeup).toHaveBeenCalledWith(lesson.attendance[1])
  })

  it('asks to save before scheduling a makeup that is not saved yet', () => {
    open({ ...lesson, attendance: [{ studentId: 11, studentName: 'Camila Rocha', status: 'absent_makeup', note: null, makeup: null }] })
    fireEvent.click(screen.getByRole('button', { name: 'Faltou' }))
    expect(screen.getByText('Salve a presença para agendar a reposição.')).toBeTruthy()
  })

  it('shows the scheduled makeup and lets it be removed', () => {
    const makeup = { lessonId: 9, date: '2027-01-05', startTime: '09:00:00', roomId: 1 }
    const { onUnmakeup } = open({ ...lesson, attendance: [{ studentId: 11, studentName: 'Camila Rocha', status: 'absent_makeup', note: null, makeup }] })
    expect(screen.getByText('Reposição em 05/01 às 09:00')).toBeTruthy()
    fireEvent.click(screen.getByRole('button', { name: 'Desmarcar' }))
    expect(onUnmakeup).toHaveBeenCalled()
  })

  it('blocks marking attendance before the day of the lesson', () => {
    open({ ...lesson, date: '2026-12-31' })
    expect(screen.getByRole('status').textContent).toContain('a partir do dia da aula')
    expect((screen.getAllByRole('button', { name: 'Presente' })[0] as HTMLButtonElement).matches(':disabled')).toBe(true)
  })

  it('lets the owner cancel the lesson', async () => {
    const { onCancelLesson } = open()
    fireEvent.click(screen.getByText('Cancelar aula'))
    await waitFor(() => expect(onCancelLesson).toHaveBeenCalledWith(true))
  })

  it('shows the failure the API gave', async () => {
    const onSave = vi.fn(async () => 'Esta aula foi cancelada: não há presença para marcar.')
    render(
      <LessonRecordModal lesson={lesson} holiday={undefined} today="2026-12-30" isOwner onSave={onSave} onCancelLesson={async () => null} onMakeup={() => {}} onUnmakeup={async () => null} onClose={() => {}} />,
    )
    fireEvent.click(screen.getByText('Salvar'))
    expect((await screen.findByRole('alert')).textContent).toContain('cancelada')
  })
})
