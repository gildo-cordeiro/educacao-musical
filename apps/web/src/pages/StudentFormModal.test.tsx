import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { StudentFormModal } from './StudentFormModal'

afterEach(cleanup)

function open(onSubmit = vi.fn(async () => null)) {
  render(<StudentFormModal student={null} onSubmit={onSubmit} onClose={() => {}} />)
  return onSubmit
}

describe('StudentFormModal', () => {
  it('asks for the name before saving', async () => {
    const onSubmit = open()
    fireEvent.click(screen.getByText('Salvar'))
    expect((await screen.findByRole('alert')).textContent).toBe('Informe o nome do aluno.')
    expect(onSubmit).not.toHaveBeenCalled()
  })

  it('masks phone and CPF and sends the guardian along', async () => {
    const onSubmit = open()
    fireEvent.change(screen.getByLabelText('Nome completo *'), { target: { value: ' Davi Souza ' } })
    fireEvent.change(screen.getByLabelText('Telefone / WhatsApp'), { target: { value: '85999991111' } })
    fireEvent.change(screen.getByLabelText('Nome do responsável'), { target: { value: 'Marta' } })
    fireEvent.change(screen.getByLabelText('CPF do responsável'), { target: { value: '12345678909' } })
    fireEvent.click(screen.getByText('Salvar'))
    await waitFor(() =>
      expect(onSubmit).toHaveBeenCalledWith({
        name: 'Davi Souza',
        birthDate: null,
        phone: '(85) 99999-1111',
        instagram: null,
        specialNeeds: null,
        active: true,
        guardian: { name: 'Marta', phone: null, cpf: '123.456.789-09' },
      }),
    )
  })

  it('needs the guardian name when other guardian data is filled', async () => {
    const onSubmit = open()
    fireEvent.change(screen.getByLabelText('Nome completo *'), { target: { value: 'Davi' } })
    fireEvent.change(screen.getByLabelText('Telefone do responsável'), { target: { value: '85988880000' } })
    fireEvent.click(screen.getByText('Salvar'))
    expect((await screen.findByRole('alert')).textContent).toBe('Informe o nome do responsável.')
    expect(onSubmit).not.toHaveBeenCalled()
  })

  it('has no CPF field when the teacher may not see the CPF', async () => {
    const onSubmit = vi.fn(async () => null)
    render(<StudentFormModal student={null} withCpf={false} onSubmit={onSubmit} onClose={() => {}} />)
    expect(screen.queryByLabelText('CPF do responsável')).toBeNull()
    fireEvent.change(screen.getByLabelText('Nome completo *'), { target: { value: 'Davi' } })
    fireEvent.change(screen.getByLabelText('Nome do responsável'), { target: { value: 'Marta' } })
    fireEvent.click(screen.getByText('Salvar'))
    await waitFor(() => expect(onSubmit).toHaveBeenCalledWith(expect.objectContaining({ guardian: { name: 'Marta', phone: null, cpf: null } })))
  })
})
