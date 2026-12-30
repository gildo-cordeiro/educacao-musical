import { useCallback, useEffect, useMemo, useState, type FormEvent } from 'react'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { Icon } from '../components/Icon'
import { Modal } from '../components/Modal'
import { MonthNav } from '../components/MonthNav'
import { formatDate, formatMoney } from '../lib/money'
import { currentMonth, todayIso } from '../lib/months'
import { groupByTeacher, PayoutsGateway, totalsOf, type Payout } from './payoutsGateway'

function failureText(failure: unknown, fallback: string): string {
  return failure instanceof ApiError ? failure.message : fallback
}

export function PayoutsPage() {
  const { api, profile } = useAuth()
  const gateway = useMemo(() => new PayoutsGateway(api), [api])
  const [month, setMonth] = useState(currentMonth)
  const [payouts, setPayouts] = useState<Payout[] | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [toMark, setToMark] = useState<number[]>([])
  const [marking, setMarking] = useState(false)
  const [paidOn, setPaidOn] = useState(todayIso)
  const [modalError, setModalError] = useState<string | null>(null)

  const load = useCallback(async () => {
    setError(null)
    setPayouts(null)
    try {
      setPayouts(await gateway.list(month))
    } catch (failure) {
      setError(failureText(failure, 'Não foi possível carregar os repasses.'))
    }
  }, [gateway, month])

  useEffect(() => {
    if (profile) void load()
  }, [profile, load])

  function startMarking(ids: number[]) {
    setModalError(null)
    setToMark(ids)
    setMarking(true)
  }

  async function copyPix(key: string) {
    await navigator.clipboard?.writeText(key)
  }

  async function markPaid(event: FormEvent) {
    event.preventDefault()
    setModalError(null)
    try {
      await gateway.markPaid(toMark, paidOn)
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
  const totals = totalsOf(payouts ?? [])
  const cards = [
    { label: 'Total', value: totals.total, tone: 'bg-surface' },
    { label: 'Pago', value: totals.paid, tone: 'bg-primary' },
    { label: 'A pagar', value: totals.pending, tone: 'bg-surface text-danger' },
  ]

  return (
    <main className="flex flex-col gap-6 px-5 md:px-0">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <h1 className="m-0 font-display text-4xl font-medium tracking-tight md:text-5xl">Repasses aos professores</h1>
        <MonthNav month={month} onChange={setMonth} />
      </div>
      {error && (
        <p role="alert" className="text-danger">
          {error}
        </p>
      )}
      {!error && payouts === null && <p className="text-muted-foreground">Carregando...</p>}
      {payouts?.length === 0 && <p className="text-muted-foreground">Nenhum repasse neste mês.</p>}
      {payouts && payouts.length > 0 && (
        <section aria-label="Resumo do mês" className="grid grid-cols-1 gap-3 sm:grid-cols-3 md:gap-4">
          {cards.map((card) => (
            <div key={card.label} className={`flex flex-col gap-1 rounded-2xl border-[1.5px] border-ink p-4 md:px-5 ${card.tone}`}>
              <span className="text-sm font-medium text-muted-foreground">{card.label}</span>
              <span className="font-display text-2xl font-semibold whitespace-nowrap md:text-3xl">{formatMoney(card.value)}</span>
            </div>
          ))}
        </section>
      )}
      {groups.map((group) => {
        const sums = totalsOf(group.payouts)
        const pendingIds = group.payouts.filter((payout) => payout.status === 'pending').map((payout) => payout.id)
        return (
          <section key={group.teacherId} className="overflow-hidden rounded-2xl border-[1.5px] border-ink bg-surface">
            <div className="flex flex-wrap items-center gap-4 px-4 py-5 md:px-6">
              <div
                aria-hidden="true"
                className="flex size-12 items-center justify-center rounded-full bg-ink font-display text-xl text-background"
              >
                {group.teacherName.charAt(0).toUpperCase()}
              </div>
              <div className="min-w-0 flex-1 basis-64">
                <h2 className="m-0 font-display text-2xl font-semibold">{group.teacherName}</h2>
                <div className="flex flex-wrap items-center gap-2 text-sm text-muted-foreground">
                  {group.teacherPixKey ? (
                    <>
                      Pix: {group.teacherPixKey}
                      <button
                        aria-label="Copiar chave Pix"
                        title="Copiar chave Pix"
                        className="inline-flex size-8 items-center justify-center rounded-xl border-[1.5px] border-ink bg-surface text-ink"
                        onClick={() => void copyPix(group.teacherPixKey ?? '')}
                      >
                        <Icon name="copy" />
                      </button>
                    </>
                  ) : (
                    'Sem chave Pix cadastrada'
                  )}
                </div>
                <div className="mt-1 text-sm">
                  A pagar <b>{formatMoney(sums.pending)}</b> · Pago <b>{formatMoney(sums.paid)}</b>
                </div>
              </div>
              {pendingIds.length > 0 && (
                <button
                  className="min-h-11 rounded-xl border-[1.5px] border-ink bg-primary px-5 text-[15px] font-semibold"
                  onClick={() => startMarking(pendingIds)}
                >
                  Pagar tudo · {formatMoney(sums.pending)}
                </button>
              )}
            </div>
            <ul className="m-0 list-none p-0">
              {group.payouts.map((payout) => (
                <li
                  key={payout.id}
                  className="flex flex-col gap-2 border-t border-ink/15 px-4 py-3 md:grid md:grid-cols-[minmax(0,2fr)_120px_170px_190px] md:items-center md:gap-4 md:px-6"
                >
                  <div>
                    <span className="text-base font-semibold">{payout.studentName}</span>
                    <span className="text-sm text-muted-foreground"> · {payout.instrumentName}</span>
                  </div>
                  <span className="font-medium">{formatMoney(payout.amount)}</span>
                  <div>
                    <span
                      className={`inline-block rounded-full px-3 py-1 text-[13px] font-semibold ${
                        payout.status === 'paid' ? 'bg-success-soft text-success' : 'bg-danger-soft text-danger-ink'
                      }`}
                    >
                      {payout.status === 'paid' ? 'Pago' : 'A pagar'}
                    </span>
                    {payout.paidOn && <span className="ml-1.5 text-[13px] text-muted-foreground">{formatDate(payout.paidOn).slice(0, 5)}</span>}
                  </div>
                  <div className="flex md:justify-end">
                    {payout.status === 'pending' ? (
                      <button
                        className="min-h-11 rounded-xl border-[1.5px] border-ink bg-primary px-5 text-[15px] font-semibold"
                        onClick={() => startMarking([payout.id])}
                      >
                        Marcar como pago
                      </button>
                    ) : (
                      <button
                        aria-label="Desfazer pagamento"
                        title="Desfazer pagamento"
                        className="inline-flex size-11 items-center justify-center rounded-xl border-[1.5px] border-ink bg-surface"
                        onClick={() => void undo(payout)}
                      >
                        <Icon name="undo" />
                      </button>
                    )}
                  </div>
                </li>
              ))}
            </ul>
          </section>
        )
      })}
      {marking && (
        <Modal title="Marcar repasses como pagos" subtitle={`${toMark.length} selecionado${toMark.length > 1 ? 's' : ''}`} onClose={() => setMarking(false)}>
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
                className="rounded-lg border-[1.5px] border-ink bg-primary px-4 py-2 font-semibold disabled:opacity-50"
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
