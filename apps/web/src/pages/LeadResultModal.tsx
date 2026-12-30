import { useState } from 'react'
import { Modal } from '../components/Modal'
import { Button } from '../components/ui/button'
import { LEAD_LABELS, type Lead, type LeadStatus } from '../lib/leads'

interface LeadResultModalProps {
  lead: Lead
  onSubmit: (status: Exclude<LeadStatus, 'enrolled'>) => Promise<string | null>
  onClose: () => void
}

const OPTIONS: Exclude<LeadStatus, 'enrolled'>[] = ['attended', 'dropped', 'scheduled']

export function LeadResultModal({ lead, onSubmit, onClose }: LeadResultModalProps) {
  const [error, setError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)

  async function choose(status: Exclude<LeadStatus, 'enrolled'>) {
    setSaving(true)
    const failure = await onSubmit(status)
    setSaving(false)
    if (failure) setError(failure)
  }

  return (
    <Modal title={`Como foi a aula de ${lead.name}?`} onClose={onClose}>
      <div className="flex flex-col gap-3">
        {OPTIONS.map((status) => (
          <Button key={status} variant={lead.status === status ? 'default' : 'secondary'} disabled={saving} onClick={() => void choose(status)}>
            {LEAD_LABELS[status]}
          </Button>
        ))}
        {error && (
          <p role="alert" className="text-danger">
            {error}
          </p>
        )}
      </div>
    </Modal>
  )
}
