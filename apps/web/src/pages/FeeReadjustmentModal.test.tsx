import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { ApiError } from '../api/apiClient'
import { FeeReadjustmentModal } from './FeeReadjustmentModal'
import type { FeeDifference } from './enrollmentsGateway'

const { post, auth } = vi.hoisted(() => {
  const post = vi.fn()
  return { post, auth: { api: { post } } }
})

vi.mock('../auth/AuthProvider', () => ({ useAuth: () => auth }))

vi.mock('../lib/months', async (importOriginal) => ({ ...(await importOriginal<typeof import('../lib/months')>()), currentMonth: () => '2026-12-01' }))

const difference = (id: number, plan: string, instrument: string, current: number, planFee: number): FeeDifference => ({
  enrollmentId: id, studentName: `Aluno ${id}`, instrumentName: instrument, planName: plan, classesPerWeek: 1, currentFee: current, planFee,
})

const differences = [
  difference(1, 'Start', 'Violão', 60, 70),
  difference(2, 'Start', 'Teclado', 60, 70),
  difference(3, 'Start', 'Violão', 50, 70),
  difference(4, 'Comfort', 'Teclado', 120, 140),
]

const summary = { enrollments: 3, openInvoices: 7, paidInvoicesKept: 0, monthlyBefore: 240, monthlyAfter: 280 }

afterEach(() => {
  cleanup()
  post.mockReset()
})

describe('FeeReadjustmentModal', () => {
  it('starts on next month with the main group of each plan chosen and shows the summary', async () => {
    post.mockResolvedValue(summary)
    render(<FeeReadjustmentModal differences={differences} onDone={() => {}} onClose={() => {}} />)
    expect((screen.getByLabelText(/Valer a partir de/) as HTMLSelectElement).value).toBe('2027-01')
    expect(await screen.findByText(/7 cobranças em aberto de janeiro de 2027 em diante serão atualizadas/)).toBeTruthy()
    expect(post).toHaveBeenCalledWith('/enrollments/fee-readjustment/preview', { fromMonth: '2027-01', enrollmentIds: [1, 2, 4] })
    expect(screen.getByText('Parece um valor combinado à parte; vem desmarcado.')).toBeTruthy()
    expect(screen.getByRole('button', { name: 'Reajustar 3 matrículas' })).toBeTruthy()
  })

  it('sends the chosen enrollments and month when confirmed', async () => {
    post.mockResolvedValue(summary)
    const onDone = vi.fn()
    render(<FeeReadjustmentModal differences={differences} onDone={onDone} onClose={() => {}} />)
    await screen.findByText(/serão atualizadas/)
    fireEvent.change(screen.getByLabelText(/Valer a partir de/), { target: { value: '2026-12' } })
    await waitFor(() => expect(post).toHaveBeenCalledWith('/enrollments/fee-readjustment/preview', { fromMonth: '2026-12', enrollmentIds: [1, 2, 4] }))
    await screen.findByText(/de dezembro de 2026 em diante/)
    fireEvent.click(screen.getByRole('button', { name: 'Reajustar 3 matrículas' }))
    await waitFor(() => expect(post).toHaveBeenCalledWith('/enrollments/fee-readjustment', { fromMonth: '2026-12', enrollmentIds: [1, 2, 4] }))
    await waitFor(() => expect(onDone).toHaveBeenCalled())
  })

  it('lets the owner include a group that came unchecked and blocks an empty choice', async () => {
    post.mockResolvedValue(summary)
    render(<FeeReadjustmentModal differences={differences} onDone={() => {}} onClose={() => {}} />)
    await screen.findByText(/serão atualizadas/)
    fireEvent.click(screen.getAllByRole('checkbox')[1]!)
    await waitFor(() => expect(post).toHaveBeenCalledWith('/enrollments/fee-readjustment/preview', { fromMonth: '2027-01', enrollmentIds: [1, 2, 3, 4] }))
    for (const box of screen.getAllByRole('checkbox')) if (box.getAttribute('aria-checked') === 'true') fireEvent.click(box)
    expect(await screen.findByText('Escolha ao menos um grupo de matrículas.')).toBeTruthy()
    expect((screen.getByRole('button', { name: /^Reajustar/ }) as HTMLButtonElement).disabled).toBe(true)
  })

  it('shows the server message when the list changed', async () => {
    post.mockImplementation(async (path: string) => {
      if (path.endsWith('/preview')) return summary
      throw new ApiError(422, 'A lista mudou. Abra o reajuste de novo.')
    })
    render(<FeeReadjustmentModal differences={differences} onDone={() => {}} onClose={() => {}} />)
    await screen.findByText(/serão atualizadas/)
    fireEvent.click(screen.getByRole('button', { name: 'Reajustar 3 matrículas' }))
    expect((await screen.findByRole('alert')).textContent).toBe('A lista mudou. Abra o reajuste de novo.')
  })
})
