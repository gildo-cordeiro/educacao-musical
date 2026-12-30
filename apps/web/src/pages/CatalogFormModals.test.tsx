import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { InstrumentFormModal, PlanFormModal, RoomFormModal } from './CatalogFormModals'

afterEach(cleanup)

describe('PlanFormModal', () => {
  function open(onSubmit = vi.fn(async () => null)) {
    render(<PlanFormModal plan={null} onSubmit={onSubmit} onClose={() => {}} />)
    return onSubmit
  }

  it('asks for the name first', async () => {
    const onSubmit = open()
    fireEvent.click(screen.getByText('Salvar'))
    expect((await screen.findByRole('alert')).textContent).toBe('Informe o nome do plano.')
    expect(onSubmit).not.toHaveBeenCalled()
  })

  it('keeps classes per week between 1 and 7', async () => {
    const onSubmit = open()
    fireEvent.change(screen.getByLabelText('Nome *'), { target: { value: 'Plano 9x' } })
    fireEvent.change(screen.getByLabelText('Aulas por semana *'), { target: { value: '9' } })
    fireEvent.click(screen.getByText('Salvar'))
    expect((await screen.findByRole('alert')).textContent).toBe('As aulas por semana vão de 1 a 7.')
    expect(onSubmit).not.toHaveBeenCalled()
  })

  it('needs both prices above zero', async () => {
    const onSubmit = open()
    fireEvent.change(screen.getByLabelText('Nome *'), { target: { value: 'Plano 2x' } })
    fireEvent.change(screen.getByLabelText('Aulas por semana *'), { target: { value: '2' } })
    fireEvent.change(screen.getByLabelText('Mensalidade para bateria (R$) *'), { target: { value: '600,00' } })
    fireEvent.click(screen.getByText('Salvar'))
    expect((await screen.findByRole('alert')).textContent).toBe('Informe os dois preços, maiores que zero.')
    expect(onSubmit).not.toHaveBeenCalled()
  })

  it('sends numbers parsed from the Brazilian format', async () => {
    const onSubmit = open()
    fireEvent.change(screen.getByLabelText('Nome *'), { target: { value: ' Plano 2x ' } })
    fireEvent.change(screen.getByLabelText('Aulas por semana *'), { target: { value: '2' } })
    fireEvent.change(screen.getByLabelText('Mensalidade para bateria (R$) *'), { target: { value: '1.600,50' } })
    fireEvent.change(screen.getByLabelText('Mensalidade para os demais instrumentos (R$) *'), { target: { value: '520' } })
    fireEvent.click(screen.getByText('Salvar'))
    await waitFor(() =>
      expect(onSubmit).toHaveBeenCalledWith({ name: 'Plano 2x', classesPerWeek: 2, drumsPrice: 1600.5, standardPrice: 520 }),
    )
  })
})

describe('InstrumentFormModal', () => {
  it('sends the chosen price tier', async () => {
    const onSubmit = vi.fn(async () => null)
    render(<InstrumentFormModal instrument={null} onSubmit={onSubmit} onClose={() => {}} />)
    fireEvent.change(screen.getByLabelText('Nome *'), { target: { value: 'Bateria' } })
    fireEvent.click(screen.getByText('Preço de bateria'))
    fireEvent.click(screen.getByText('Salvar'))
    await waitFor(() => expect(onSubmit).toHaveBeenCalledWith({ name: 'Bateria', priceTier: 'drums' }))
  })

  it('shows the server message when saving fails', async () => {
    const onSubmit = vi.fn(async () => 'Esse cadastro já existe.')
    render(<InstrumentFormModal instrument={null} onSubmit={onSubmit} onClose={() => {}} />)
    fireEvent.change(screen.getByLabelText('Nome *'), { target: { value: 'Violão' } })
    fireEvent.click(screen.getByText('Salvar'))
    expect((await screen.findByRole('alert')).textContent).toBe('Esse cadastro já existe.')
  })
})

describe('RoomFormModal', () => {
  it('asks for the name', async () => {
    const onSubmit = vi.fn(async () => null)
    render(<RoomFormModal room={null} onSubmit={onSubmit} onClose={() => {}} />)
    fireEvent.click(screen.getByText('Salvar'))
    expect((await screen.findByRole('alert')).textContent).toBe('Informe o nome da sala.')
    expect(onSubmit).not.toHaveBeenCalled()
  })
})
