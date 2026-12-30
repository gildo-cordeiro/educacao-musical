import { useState, type FormEvent } from 'react'
import { Modal } from '../components/Modal'
import { formatMoney } from '../lib/money'
import type { Invoice, PaymentMethod } from './invoicesGateway'

const METHODS: { value: PaymentMethod; label: string }[] = [
  { value: 'pix', label: 'Pix' },
  { value: 'cash', label: 'Dinheiro' },
  { value: 'card', label: 'Cartão' },
]

interface PaymentModalProps {
  invoice: Invoice
  today: string
  onSubmit: (paidOn: string, method: PaymentMethod, cardFee: number | null) => Promise<string | null>
  onClose: () => void
}

export function PaymentModal({ invoice, today, onSubmit, onClose }: PaymentModalProps) {
  const [paidOn, setPaidOn] = useState(today)
  const [method, setMethod] = useState<PaymentMethod>('pix')
  const [cardFee, setCardFee] = useState('')
  const [error, setError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)

  async function submit(event: FormEvent) {
    event.preventDefault()
    const fee = method === 'card' && cardFee.trim() ? Number(cardFee.replace(',', '.')) : null
    if (fee !== null && (Number.isNaN(fee) || fee < 0)) {
      setError('Informe a taxa da maquininha com números, como 3,50.')
      return
    }
    setSaving(true)
    const failure = await onSubmit(paidOn, method, fee)
    setSaving(false)
    if (failure) setError(failure)
  }

  return (
    <Modal title="Registrar pagamento" subtitle={`${invoice.studentName} · ${formatMoney(invoice.amount)}`} onClose={onClose}>
      <form onSubmit={submit} className="flex flex-col gap-4">
        <label className="flex flex-col gap-1">
          Data do pagamento
          <input
            type="date"
            className="rounded-lg border-[1.5px] border-ink bg-surface p-3"
            value={paidOn}
            max={today}
            onChange={(event) => setPaidOn(event.target.value)}
          />
        </label>
        <label className="flex flex-col gap-1">
          Forma de pagamento
          <select
            className="rounded-lg border-[1.5px] border-ink bg-surface p-3"
            value={method}
            onChange={(event) => setMethod(event.target.value as PaymentMethod)}
          >
            {METHODS.map((option) => (
              <option key={option.value} value={option.value}>
                {option.label}
              </option>
            ))}
          </select>
        </label>
        {method === 'card' && (
          <label className="flex flex-col gap-1">
            Taxa da maquininha (R$)
            <input
              inputMode="decimal"
              className="rounded-lg border-[1.5px] border-ink bg-surface p-3"
              value={cardFee}
              onChange={(event) => setCardFee(event.target.value)}
            />
          </label>
        )}
        {error && (
          <p role="alert" className="text-danger">
            {error}
          </p>
        )}
        <div className="form-actions flex justify-end gap-3">
          <button type="button" className="px-4 py-2 underline" onClick={onClose}>
            Cancelar
          </button>
          <button
            type="submit"
            disabled={saving || !paidOn}
            className="rounded-lg border-[1.5px] border-ink bg-primary px-4 py-2 font-semibold disabled:opacity-50"
          >
            {saving ? 'Salvando...' : 'Salvar'}
          </button>
        </div>
      </form>
    </Modal>
  )
}
