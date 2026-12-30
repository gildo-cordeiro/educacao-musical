import { useState } from 'react'
import { Modal } from '../components/Modal'
import { formatDate } from '../lib/money'
import type { Invoice } from './invoicesGateway'
import { Button } from '../components/ui/button'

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
        <Button type="button" variant="ghost" onClick={onClose}>
          Cancelar
        </Button>
        <Button type="button" disabled={saving} onClick={() => void confirm()}>
          {saving ? 'Desfazendo...' : 'Desfazer pagamento'}
        </Button>
      </div>
    </Modal>
  )
}
