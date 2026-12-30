import { useState } from 'react'
import { Modal } from './Modal'
import { Button } from './ui/button'

interface DeleteButtonProps {
  title: string
  subtitle?: string
  hint?: string
  onDelete: () => Promise<string | null>
}

export function DeleteButton({ title, subtitle, hint = 'Se houver histórico, a exclusão é recusada e o motivo aparece aqui.', onDelete }: DeleteButtonProps) {
  const [asking, setAsking] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)

  async function confirm() {
    setBusy(true)
    const failure = await onDelete()
    setBusy(false)
    if (failure) setError(failure)
  }

  function close() {
    setAsking(false)
    setError(null)
  }

  return (
    <>
      <Button type="button" variant="ghost" className="px-0 text-danger hover:bg-transparent" onClick={() => setAsking(true)}>
        Excluir
      </Button>
      {asking && (
        <Modal title={title} subtitle={subtitle} onClose={close}>
          <p className="m-0">{hint}</p>
          {error && (
            <p role="alert" className="mt-3 text-danger">
              {error}
            </p>
          )}
          <div className="form-actions mt-4 flex justify-end gap-3">
            <Button type="button" variant="ghost" onClick={close}>
              Cancelar
            </Button>
            <Button type="button" variant="destructive" disabled={busy} onClick={() => void confirm()}>
              Excluir
            </Button>
          </div>
        </Modal>
      )}
    </>
  )
}
