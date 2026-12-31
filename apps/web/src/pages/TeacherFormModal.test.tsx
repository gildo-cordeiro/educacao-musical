import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { TeacherFormModal } from './TeacherFormModal'
import type { Teacher } from './teachersGateway'

afterEach(cleanup)

const instruments = [
  { id: 1, name: 'Violão', priceTier: 'standard' as const },
  { id: 2, name: 'Bateria', priceTier: 'drums' as const },
]

const teacher: Teacher = {
  id: 7,
  name: 'Carla Nunes',
  phone: '85976543210',
  pixKey: null,
  payoutPercentage: 50,
  active: true,
  hasLogin: false,
  instruments: [{ id: 2, name: 'Bateria' }],
}

function open(current: Teacher | null = null, onSubmit = vi.fn(async () => null), onInvite = vi.fn(async () => '123456')) {
  render(<TeacherFormModal teacher={current} instruments={instruments} onSubmit={onSubmit} onInvite={onInvite} onClose={() => {}} />)
  return { onSubmit, onInvite }
}

describe('TeacherFormModal', () => {
  it('asks for the name before saving', async () => {
    const { onSubmit } = open()
    fireEvent.click(screen.getByText('Salvar'))
    expect((await screen.findByRole('alert')).textContent).toBe('Informe o nome do professor.')
    expect(onSubmit).not.toHaveBeenCalled()
  })

  it('keeps the payout between 0 and 100', async () => {
    const { onSubmit } = open()
    fireEvent.change(screen.getByLabelText('Nome *'), { target: { value: 'Paulo' } })
    fireEvent.change(screen.getByLabelText('Repasse (%)'), { target: { value: '120' } })
    fireEvent.click(screen.getByText('Salvar'))
    expect((await screen.findByRole('alert')).textContent).toBe('O percentual do repasse vai de 0 a 100.')
    expect(onSubmit).not.toHaveBeenCalled()
  })

  it('sends the chosen instruments and the masked phone', async () => {
    const { onSubmit } = open()
    fireEvent.change(screen.getByLabelText('Nome *'), { target: { value: ' Paulo Dias ' } })
    fireEvent.change(screen.getByLabelText(/Celular/), { target: { value: '85965432109' } })
    fireEvent.click(screen.getByText('Violão'))
    fireEvent.click(screen.getByText('Salvar'))
    await waitFor(() =>
      expect(onSubmit).toHaveBeenCalledWith({
        name: 'Paulo Dias',
        phone: '(85) 96543-2109',
        pixKey: null,
        payoutPercentage: 50,
        active: true,
        instrumentIds: [1],
      }),
    )
  })

  it('generates the access code for an existing teacher', async () => {
    const { onInvite } = open(teacher)
    fireEvent.click(screen.getByText('Gerar código para nova senha'))
    expect((await screen.findByRole('status')).textContent).toContain('123456')
    expect(onInvite).toHaveBeenCalledWith(teacher, '5585976543210@tel.invalid')
  })

  it('does not offer the code for a new teacher', () => {
    open()
    expect(screen.queryByText('Gerar código para nova senha')).toBeNull()
  })

  it('offers Excluir only when editing and only after confirming', async () => {
    const onDelete = vi.fn(async () => null)
    const { rerender } = render(<TeacherFormModal teacher={null} instruments={instruments} onSubmit={async () => null} onInvite={async () => null} onDelete={onDelete} onClose={() => {}} />)
    expect(screen.queryByText('Excluir')).toBeNull()
    rerender(<TeacherFormModal teacher={teacher} instruments={instruments} onSubmit={async () => null} onInvite={async () => null} onDelete={onDelete} onClose={() => {}} />)
    fireEvent.click(screen.getByText('Excluir'))
    expect(onDelete).not.toHaveBeenCalled()
    fireEvent.click(screen.getAllByText('Excluir')[1]!)
    await waitFor(() => expect(onDelete).toHaveBeenCalledWith(teacher))
  })

  it('gives a teacher who manages teachers no pay, Pix key or access code', async () => {
    const onSubmit = vi.fn(async () => null)
    render(<TeacherFormModal teacher={teacher} instruments={instruments} onSubmit={onSubmit} onInvite={vi.fn()} onClose={() => {}} limited />)
    expect(screen.queryByLabelText('Repasse (%)')).toBeNull()
    expect(screen.queryByLabelText('Chave Pix')).toBeNull()
    expect(screen.queryByText('Gerar código para nova senha')).toBeNull()
    fireEvent.click(screen.getByText('Salvar'))
    await waitFor(() => expect(onSubmit).toHaveBeenCalledTimes(1))
    expect(onSubmit).toHaveBeenCalledWith(expect.objectContaining({ name: 'Carla Nunes', pixKey: null, payoutPercentage: 0 }))
  })
})
