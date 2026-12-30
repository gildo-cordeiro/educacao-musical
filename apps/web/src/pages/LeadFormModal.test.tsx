import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import type { Lead } from '../lib/leads'
import { LeadFormModal } from './LeadFormModal'
import { LeadResultModal } from './LeadResultModal'

afterEach(cleanup)

const instruments = [{ id: 1, name: 'Violão' }]
const teachers = [{ id: 2, name: 'Rodrigo Mendes' }]
const lead: Lead = {
  id: 9,
  name: 'Marina Costa',
  phone: '85900000000',
  instrumentId: 1,
  instrumentName: 'Violão',
  teacherId: 2,
  teacherName: 'Rodrigo Mendes',
  trialClassAt: '2027-01-06T18:00:00Z',
  status: 'scheduled',
  studentId: null,
}

function open(current: Lead | null = null, onSubmit = vi.fn(async () => null)) {
  render(<LeadFormModal lead={current} instruments={instruments} teachers={teachers} onSubmit={onSubmit} onClose={() => {}} />)
  return { onSubmit }
}

describe('LeadFormModal', () => {
  it('asks for the name and for the trial class before saving', async () => {
    const { onSubmit } = open()
    fireEvent.click(screen.getByText('Salvar'))
    expect((await screen.findByRole('alert')).textContent).toBe('Informe o nome do interessado.')
    fireEvent.change(screen.getByLabelText('Nome *'), { target: { value: 'Paulo' } })
    fireEvent.click(screen.getByText('Salvar'))
    await waitFor(() => expect(screen.getByRole('alert').textContent).toBe('Informe o dia e a hora da aula experimental.'))
    expect(onSubmit).not.toHaveBeenCalled()
  })

  it('sends the phone as digits and the trial class with the school offset', async () => {
    const { onSubmit } = open()
    fireEvent.change(screen.getByLabelText('Nome *'), { target: { value: 'Paulo' } })
    fireEvent.change(screen.getByLabelText('Telefone / WhatsApp'), { target: { value: '85987654321' } })
    fireEvent.change(screen.getByLabelText('Dia da aula experimental *'), { target: { value: '2027-01-06' } })
    fireEvent.click(screen.getByText('Salvar'))
    await waitFor(() => expect(onSubmit).toHaveBeenCalled())
    expect(onSubmit).toHaveBeenCalledWith({
      name: 'Paulo',
      phone: '85987654321',
      instrumentId: null,
      teacherId: null,
      trialClassAt: '2027-01-06T14:00:00-03:00',
      status: null,
    })
  })

  it('edits an existing lead with its result', async () => {
    const { onSubmit } = open(lead)
    expect((screen.getByLabelText('Nome *') as HTMLInputElement).value).toBe('Marina Costa')
    expect((screen.getByLabelText('Hora *') as HTMLInputElement).value).toBe('15:00')
    fireEvent.change(screen.getByLabelText('Resultado'), { target: { value: 'attended' } })
    fireEvent.click(screen.getByText('Salvar'))
    await waitFor(() => expect(onSubmit).toHaveBeenCalled())
    expect((onSubmit.mock.calls as unknown[][])[0]?.[0]).toMatchObject({ instrumentId: 1, teacherId: 2, trialClassAt: '2027-01-06T15:00:00-03:00', status: 'attended' })
  })

  it('hides the result of an enrolled lead', () => {
    open({ ...lead, status: 'enrolled', studentId: 4 })
    expect(screen.queryByLabelText('Resultado')).toBeNull()
  })
})

describe('LeadResultModal', () => {
  it('sends the chosen result', async () => {
    const onSubmit = vi.fn(async () => null)
    render(<LeadResultModal lead={lead} onSubmit={onSubmit} onClose={() => {}} />)
    fireEvent.click(screen.getByRole('button', { name: 'Compareceu' }))
    await waitFor(() => expect(onSubmit).toHaveBeenCalledWith('attended'))
  })

  it('shows the failure', async () => {
    render(<LeadResultModal lead={lead} onSubmit={async () => 'Este interessado já está matriculado.'} onClose={() => {}} />)
    fireEvent.click(screen.getByRole('button', { name: 'Desistiu' }))
    expect((await screen.findByRole('alert')).textContent).toContain('matriculado')
  })
})
