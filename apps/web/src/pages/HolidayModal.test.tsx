import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { HolidayModal } from './HolidayModal'

afterEach(cleanup)

describe('HolidayModal', () => {
  it('marks a holiday with the typed name, or without a name', async () => {
    const onSave = vi.fn(async () => null)
    render(<HolidayModal date="2027-01-01" holiday={undefined} onSave={onSave} onRemove={async () => null} onClose={() => {}} />)
    fireEvent.click(screen.getByRole('button', { name: 'Marcar feriado' }))
    await waitFor(() => expect(onSave).toHaveBeenCalledWith(null))
    fireEvent.change(screen.getByLabelText('Nome do feriado (opcional)'), { target: { value: ' Ano Novo ' } })
    fireEvent.click(screen.getByRole('button', { name: 'Marcar feriado' }))
    await waitFor(() => expect(onSave).toHaveBeenLastCalledWith('Ano Novo'))
  })

  it('removes an existing holiday', async () => {
    const onRemove = vi.fn(async () => null)
    render(<HolidayModal date="2027-01-01" holiday={{ date: '2027-01-01', name: 'Ano Novo' }} onSave={async () => null} onRemove={onRemove} onClose={() => {}} />)
    fireEvent.click(screen.getByRole('button', { name: 'Desmarcar feriado' }))
    await waitFor(() => expect(onRemove).toHaveBeenCalled())
  })

  it('shows the failure', async () => {
    render(<HolidayModal date="2027-01-01" holiday={undefined} onSave={async () => 'Só o administrador da escola pode fazer isso.'} onRemove={async () => null} onClose={() => {}} />)
    fireEvent.click(screen.getByRole('button', { name: 'Marcar feriado' }))
    expect((await screen.findByRole('alert')).textContent).toContain('administrador')
  })
})
