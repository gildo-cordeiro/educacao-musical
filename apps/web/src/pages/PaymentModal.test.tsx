import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { PaymentModal } from './PaymentModal'
import type { Invoice } from './invoicesGateway'

const invoice: Invoice = {
  id: 1,
  referenceMonth: '2027-03-01',
  dueDate: '2027-03-10',
  amount: 200,
  status: 'open',
  paidOn: null,
  paymentMethod: null,
  schoolNet: null,
  studentName: 'Ana',
  studentPhone: null,
  guardianName: null,
  guardianPhone: null,
  instrumentName: 'Violão',
}

afterEach(cleanup)

describe('PaymentModal', () => {
  it('sends the date and method of the payment', async () => {
    const onSubmit = vi.fn(async () => null)
    render(<PaymentModal invoice={invoice} today="2027-03-05" onSubmit={onSubmit} onClose={() => {}} />)
    fireEvent.click(screen.getByText('Salvar'))
    await waitFor(() => expect(onSubmit).toHaveBeenCalledWith('2027-03-05', 'pix', null))
  })

  it('asks for the machine fee only on card and sends it as a number', async () => {
    const onSubmit = vi.fn(async () => null)
    render(<PaymentModal invoice={invoice} today="2027-03-05" onSubmit={onSubmit} onClose={() => {}} />)
    expect(screen.queryByText('Taxa da maquininha (R$)')).toBeNull()
    fireEvent.change(screen.getByLabelText('Forma de pagamento'), { target: { value: 'card' } })
    fireEvent.change(screen.getByLabelText('Taxa da maquininha (R$)'), { target: { value: '3,5' } })
    fireEvent.click(screen.getByText('Salvar'))
    await waitFor(() => expect(onSubmit).toHaveBeenCalledWith('2027-03-05', 'card', 3.5))
  })

  it('shows the message the API refused with', async () => {
    const onSubmit = vi.fn(async () => 'Esta mensalidade já foi paga.')
    render(<PaymentModal invoice={invoice} today="2027-03-05" onSubmit={onSubmit} onClose={() => {}} />)
    fireEvent.click(screen.getByText('Salvar'))
    expect((await screen.findByRole('alert')).textContent).toBe('Esta mensalidade já foi paga.')
  })
})
