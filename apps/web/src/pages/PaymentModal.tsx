import { stackedField } from '@/lib/utils'
import { useState, type FormEvent } from 'react'
import { Modal } from '../components/Modal'
import { formatMoney } from '../lib/money'
import type { Invoice, PaymentMethod } from './invoicesGateway'
import { Button } from '../components/ui/button'
import { Input } from '../components/ui/input'
import { Label } from '../components/ui/label'
import { NativeSelect } from '../components/ui/native-select'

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
        <Label className={stackedField}>
          Data do pagamento
          <Input
            type="date"
            value={paidOn}
            max={today}
            onChange={(event) => setPaidOn(event.target.value)}
          />
        </Label>
        <Label className={stackedField}>
          Forma de pagamento
          <NativeSelect
            value={method}
            onChange={(event) => setMethod(event.target.value as PaymentMethod)}
          >
            {METHODS.map((option) => (
              <option key={option.value} value={option.value}>
                {option.label}
              </option>
            ))}
          </NativeSelect>
        </Label>
        {method === 'card' && (
          <Label className={stackedField}>
            Taxa da maquininha (R$)
            <Input
              inputMode="decimal"
              value={cardFee}
              onChange={(event) => setCardFee(event.target.value)}
            />
          </Label>
        )}
        {error && (
          <p role="alert" className="text-danger">
            {error}
          </p>
        )}
        <div className="form-actions flex justify-end gap-3">
          <Button type="button" variant="ghost" onClick={onClose}>
            Cancelar
          </Button>
          <Button type="submit" disabled={saving || !paidOn}>
            {saving ? 'Salvando...' : 'Salvar'}
          </Button>
        </div>
      </form>
    </Modal>
  )
}
