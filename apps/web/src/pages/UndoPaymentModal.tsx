import { useState } from 'react'
import { Modal } from '../components/Modal'
import { formatDate } from '../lib/money'
import type { Invoice } from './invoicesGateway'

interface UndoPaymentModalProps {
  invoice: Invoice
  onConfirm: () => Promise<string | null>
  onClose: () => void
}

export function UndoPaymentModal({ invoice, onConfirm, onClose }: UndoPaymentModalProps) {
  const [error, setError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)

  async function confirm() {
    setSaving(true)
    const failure = await onConfirm()
    setSaving(false)
    if (failure) setError(failure)
  }

  return (
    <Modal
      title="Desfazer pagamento"
      subtitle={`${invoice.studentName}${invoice.paidOn ? ` · pago em ${formatDate(invoice.paidOn)}` : ''}`}
      onClose={onClose}
    >
      <p className="m-0">A mensalidade volta a ficar em aberto.</p>
      {error && (
        <p role="alert" className="mt-3 text-danger">
          {error}
        </p>
      )}
      <div className="form-actions mt-4 flex justify-end gap-3">
        <button type="button" className="px-4 py-2 underline" onClick={onClose}>
          Cancelar
        </button>
        <button
          type="button"
          disabled={saving}
          className="rounded-lg border-[1.5px] border-ink bg-primary px-4 py-2 font-semibold disabled:opacity-50"
          onClick={() => void confirm()}
        >
          {saving ? 'Desfazendo...' : 'Desfazer pagamento'}
        </button>
      </div>
    </Modal>
  )
}
