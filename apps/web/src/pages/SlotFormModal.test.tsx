import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { SlotFormModal } from './SlotFormModal'
import type { Slot } from './slotsGateway'

afterEach(cleanup)

const teachers = [
  { id: 4, name: 'Rodrigo', active: true, instruments: [] },
  { id: 5, name: 'Marta', active: true, instruments: [] },
]
const rooms = [
  { id: 1, name: 'Sala 1' },
  { id: 2, name: 'Sala 2' },
]

function slot(overrides: Partial<Slot> = {}): Slot {
  return {
    id: 9, teacherId: 4, teacherName: 'Rodrigo', roomId: 1, roomName: 'Sala 1', weekday: 2, startTime: '17:00:00',
    durationMin: 60, kind: 'individual', capacity: 1, active: true, students: [], ...overrides,
  }
}

function renderModal(props: Partial<React.ComponentProps<typeof SlotFormModal>> = {}) {
  const onSave = vi.fn(async () => null)
  const onDelete = vi.fn(async () => null)
  render(
    <SlotFormModal slot={null} teachers={teachers} rooms={rooms} today="2026-12-30" onSave={onSave} onDelete={onDelete} onClose={() => {}} {...props} />,
  )
  return { onSave, onDelete }
}

describe('SlotFormModal', () => {
  it('creates a slot starting from the clicked day and time', async () => {
    const { onSave } = renderModal({ prefill: { weekday: 3, startTime: '10:30' } })
    expect(screen.getByText('Novo horário')).toBeTruthy()
    fireEvent.change(screen.getByLabelText('Professor *'), { target: { value: '5' } })
    fireEvent.change(screen.getByLabelText('Sala *'), { target: { value: '2' } })
    fireEvent.click(screen.getByRole('button', { name: 'Salvar' }))
    await waitFor(() =>
      expect(onSave).toHaveBeenCalledWith({
        teacherId: 5, roomId: 2, weekday: 3, startTime: '10:30', durationMin: 60, kind: 'individual', capacity: 1, active: true,
      }),
    )
  })

  it('gives a teacher no teacher field and saves the slot as their own', async () => {
    const { onSave } = renderModal({ teachers: [], fixedTeacherId: 4, prefill: { weekday: 3, startTime: '10:30' } })
    expect(screen.queryByLabelText('Professor *')).toBeNull()
    fireEvent.change(screen.getByLabelText('Sala *'), { target: { value: '2' } })
    fireEvent.click(screen.getByRole('button', { name: 'Salvar' }))
    await waitFor(() => expect(onSave).toHaveBeenCalledWith(expect.objectContaining({ teacherId: 4, roomId: 2 })))
  })

  it('refuses a group with one spot', async () => {
    const { onSave } = renderModal()
    fireEvent.change(screen.getByLabelText('Professor *'), { target: { value: '4' } })
    fireEvent.change(screen.getByLabelText('Sala *'), { target: { value: '1' } })
    fireEvent.click(screen.getByRole('button', { name: 'Grupo' }))
    fireEvent.change(screen.getByLabelText(/Vagas/), { target: { value: '1' } })
    fireEvent.click(screen.getByRole('button', { name: 'Salvar' }))
    expect((await screen.findByRole('alert')).textContent).toContain('2')
    expect(onSave).not.toHaveBeenCalled()
  })

  it('locks the teacher, the active switch and the delete button when there are students', () => {
    renderModal({ slot: slot({ students: [{ enrollmentId: 1, studentId: 2, studentName: 'Ana' }] }) })
    expect((screen.getByLabelText(/Professor/) as HTMLSelectElement).disabled).toBe(true)
    expect(screen.getByRole('switch').hasAttribute('disabled')).toBe(true)
    expect((screen.getByRole('button', { name: 'Excluir horário' }) as HTMLButtonElement).disabled).toBe(true)
    expect(screen.getByText('Ana')).toBeTruthy()
  })

  it('asks before deleting a free slot and deletes only after confirming', async () => {
    const { onDelete } = renderModal({ slot: slot() })
    fireEvent.click(screen.getByRole('button', { name: 'Excluir horário' }))
    expect(onDelete).not.toHaveBeenCalled()
    fireEvent.click(screen.getByRole('button', { name: 'Voltar' }))
    expect(screen.queryByRole('button', { name: 'Voltar' })).toBeNull()
    fireEvent.click(screen.getByRole('button', { name: 'Excluir horário' }))
    fireEvent.click(screen.getAllByRole('button', { name: 'Excluir horário' }).at(0)!)
    await waitFor(() => expect(onDelete).toHaveBeenCalledTimes(1))
  })

  it('shows the failure the API returns', async () => {
    renderModal({ slot: slot(), onSave: async () => 'Já existe um horário nessa sala, nesse dia e hora.' })
    fireEvent.click(screen.getByRole('button', { name: 'Salvar' }))
    expect((await screen.findByRole('alert')).textContent).toContain('nessa sala')
  })
})
