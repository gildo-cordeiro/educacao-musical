import { useCallback, useEffect, useMemo, useState, type FormEvent } from 'react'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { AppHeader } from '../components/AppHeader'
import { Modal } from '../components/Modal'
import { MonthNav } from '../components/MonthNav'
import { formatDate, formatMoney } from '../lib/money'
import { currentMonth, todayIso } from '../lib/months'
import { groupByTeacher, PayoutsGateway, type Payout } from './payoutsGateway'

function failureText(failure: unknown, fallback: string): string {
  return failure instanceof ApiError ? failure.message : fallback
}

export function PayoutsPage() {
  const { api, profile } = useAuth()
  const gateway = useMemo(() => new PayoutsGateway(api), [api])
  const [month, setMonth] = useState(currentMonth)
  const [payouts, setPayouts] = useState<Payout[] | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [selected, setSelected] = useState<Set<number>>(new Set())
  const [marking, setMarking] = useState(false)
  const [paidOn, setPaidOn] = useState(todayIso)
  const [modalError, setModalError] = useState<string | null>(null)

  const load = useCallback(async () => {
    setError(null)
    setPayouts(null)
    setSelected(new Set())
    try {
      setPayouts(await gateway.list(month))
    } catch (failure) {
      setError(failureText(failure, 'Não foi possível carregar os repasses.'))
    }
  }, [gateway, month])

  useEffect(() => {
    if (profile) void load()
  }, [profile, load])

  function toggle(id: number) {
    setSelected((current) => {
      const next = new Set(current)
      if (next.has(id)) next.delete(id)
      else next.add(id)
      return next
    })
  }

  async function markPaid(event: FormEvent) {
    event.preventDefault()
    setModalError(null)
    try {
      await gateway.markPaid([...selected], paidOn)
    } catch (failure) {
      setModalError(failureText(failure, 'Não foi possível marcar os repasses como pagos.'))
      return
    }
    setMarking(false)
    await load()
  }

  async function undo(payout: Payout) {
    try {
      await gateway.undoPayment(payout.id)
    } catch (failure) {
      setError(failureText(failure, 'Não foi possível desfazer o pagamento do repasse.'))
      return
    }
    await load()
  }

  const groups = groupByTeacher(payouts ?? [])

  return (
    <main className="mx-auto flex max-w-3xl flex-col gap-4 p-4">
      <AppHeader />
      <h1 className="m-0 font-display text-4xl font-medium tracking-tight">Repasses</h1>
      <MonthNav month={month} onChange={setMonth} />
      {error && (
        <p role="alert" className="text-danger">
          {error}
        </p>
      )}
      {!error && payouts === null && <p className="text-muted">Carregando...</p>}
      {payouts?.length === 0 && <p className="text-muted">Nenhum repasse neste mês.</p>}
      {groups.map((group) => (
        <section key={group.teacherId} className="rounded-2xl border-[1.5px] border-ink bg-surface p-4">
          <h2 className="m-0 font-display text-xl font-medium">{group.teacherName}</h2>
          {group.teacherPixKey && <p className="m-0 text-sm text-muted">Pix: {group.teacherPixKey}</p>}
          <ul className="mt-2 flex flex-col gap-2">
            {group.payouts.map((payout) => (
              <li key={payout.id} className="flex items-center justify-between gap-2">
                <label className="flex items-center gap-2">
                  {payout.status === 'pending' && (
                    <input type="checkbox" checked={selected.has(payout.id)} onChange={() => toggle(payout.id)} />
                  )}
                  <span>
                    {payout.studentName} · {payout.instrumentName}
                    {payout.paidOn && <span className="text-muted"> · pago em {formatDate(payout.paidOn)}</span>}
                  </span>
                </label>
                <span className="flex items-center gap-3">
                  {formatMoney(payout.amount)}
                  {payout.status === 'paid' && (
                    <button className="text-sm underline" onClick={() => void undo(payout)}>
                      Desfazer
                    </button>
                  )}
                </span>
              </li>
            ))}
          </ul>
        </section>
      ))}
      {selected.size > 0 && (
        <button
          className="sticky bottom-4 rounded-lg border-[1.5px] border-ink bg-accent px-4 py-3 font-semibold"
          onClick={() => {
            setModalError(null)
            setMarking(true)
          }}
        >
          Marcar {selected.size} como pago{selected.size > 1 ? 's' : ''}
        </button>
      )}
      {marking && (
        <Modal title="Marcar repasses como pagos" subtitle={`${selected.size} selecionado${selected.size > 1 ? 's' : ''}`} onClose={() => setMarking(false)}>
          <form onSubmit={markPaid} className="flex flex-col gap-4">
            <label className="flex flex-col gap-1">
              Data do pagamento
              <input
                type="date"
                className="rounded-lg border-[1.5px] border-ink bg-surface p-3"
                value={paidOn}
                max={todayIso()}
                onChange={(event) => setPaidOn(event.target.value)}
              />
            </label>
            {modalError && (
              <p role="alert" className="text-danger">
                {modalError}
              </p>
            )}
            <div className="form-actions flex justify-end gap-3">
              <button type="button" className="px-4 py-2 underline" onClick={() => setMarking(false)}>
                Cancelar
              </button>
              <button
                type="submit"
                disabled={!paidOn}
                className="rounded-lg border-[1.5px] border-ink bg-accent px-4 py-2 font-semibold disabled:opacity-50"
              >
                Salvar
              </button>
            </div>
          </form>
        </Modal>
      )}
    </main>
  )
}
