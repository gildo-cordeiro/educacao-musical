import { Wallet } from 'lucide-react'
import { useCallback, useEffect, useMemo, useState } from 'react'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { EmptyState } from '../components/EmptyState'
import { ListSkeleton } from '../components/LoadingSkeletons'
import { MonthNav } from '../components/MonthNav'
import { Badge } from '../components/ui/badge'
import { formatDate, formatMoney } from '../lib/money'
import { currentMonth } from '../lib/months'
import { listBox, listItems, listRow } from '../lib/utils'
import { PayoutsGateway, type MyPayouts } from './payoutsGateway'

function countText(count: number): string {
  return `${count} ${count === 1 ? 'mensalidade' : 'mensalidades'}`
}

export function MyPayoutsPage() {
  const { api, profile } = useAuth()
  const gateway = useMemo(() => new PayoutsGateway(api), [api])
  const [month, setMonth] = useState(currentMonth)
  const [payouts, setPayouts] = useState<MyPayouts | null>(null)
  const [error, setError] = useState<string | null>(null)

  const load = useCallback(async () => {
    setError(null)
    setPayouts(null)
    try {
      setPayouts(await gateway.mine(month))
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : 'Não foi possível carregar os seus repasses.')
    }
  }, [gateway, month])

  useEffect(() => {
    if (profile) void load()
  }, [profile, load])

  return (
    <main className="flex flex-col gap-6 px-5 md:px-0">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <h1 className="m-0 font-display text-4xl font-medium tracking-tight md:text-5xl">Meus repasses</h1>
        <MonthNav month={month} onChange={setMonth} />
      </div>
      {error && (
        <p role="alert" className="text-danger">
          {error}
        </p>
      )}
      {!error && payouts === null && <ListSkeleton summary />}
      {payouts && payouts.groups.length === 0 && (
        <EmptyState
          icon={Wallet}
          title="Nenhum repasse neste mês"
          hint="Os repasses aparecem quando as mensalidades dos seus alunos são pagas. Veja outro mês nas setas."
        />
      )}
      {payouts && payouts.groups.length > 0 && (
        <>
          <section aria-label="Resumo do mês" className="grid grid-cols-2 gap-3 md:gap-4">
            <div className="flex flex-col gap-1 rounded-2xl border border-line shadow-card bg-primary p-4 md:px-5">
              <span className="text-sm font-medium">Recebido</span>
              <span className="font-display text-2xl font-semibold whitespace-nowrap md:text-3xl">{formatMoney(payouts.received)}</span>
              <span className="text-[13px]">{countText(payouts.receivedCount)}</span>
            </div>
            <div className="flex flex-col gap-1 rounded-2xl border border-line shadow-card bg-surface p-4 md:px-5">
              <span className="text-sm font-medium text-muted-foreground">A receber</span>
              <span className="font-display text-2xl font-semibold whitespace-nowrap md:text-3xl">{formatMoney(payouts.toReceive)}</span>
              <span className="text-[13px] text-muted-foreground">{countText(payouts.toReceiveCount)}</span>
            </div>
          </section>
          <section aria-label="Pagamentos do mês" className={listBox}>
            <h2 className="m-0 px-4 pt-4 pb-2 font-display text-xl font-medium md:px-6">Pagamentos do mês</h2>
            <ul className={listItems}>
              {payouts.groups.map((group) => (
                <li key={`${group.status}-${group.paidOn ?? 'open'}`} className={`${listRow} flex items-center gap-3 p-3.5 md:px-6`}>
                  <div className="min-w-0 flex-1">
                    <p className="m-0 text-base font-medium">{group.paidOn ? `Pago em ${formatDate(group.paidOn).slice(0, 5)}` : 'Aguardando pagamento'}</p>
                    <p className="m-0 text-[13px] text-muted-foreground">Referente a {countText(group.payouts)}</p>
                  </div>
                  <div className="flex flex-col items-end gap-1">
                    <span className="text-base font-semibold">{formatMoney(group.total)}</span>
                    <Badge variant={group.status === 'paid' ? 'success' : 'warning'}>{group.status === 'paid' ? 'Pago' : 'A receber'}</Badge>
                  </div>
                </li>
              ))}
            </ul>
          </section>
          {payouts.details && (
            <section aria-label="Por aluno" className={listBox}>
              <h2 className="m-0 px-4 pt-4 pb-2 font-display text-xl font-medium md:px-6">Por aluno</h2>
              <ul className={listItems}>
                {payouts.details.map((detail) => (
                  <li key={detail.id} className={`${listRow} flex items-center gap-3 p-3.5 md:px-6`}>
                    <div className="min-w-0 flex-1">
                      <p className="m-0 text-base font-medium">{detail.studentName}</p>
                      <p className="m-0 text-[13px] text-muted-foreground">
                        {detail.instrumentName} · {detail.paidOn ? `pago em ${formatDate(detail.paidOn).slice(0, 5)}` : 'aguardando pagamento'}
                      </p>
                    </div>
                    <div className="flex flex-col items-end gap-1">
                      <span className="text-base font-semibold">{formatMoney(detail.amount)}</span>
                      <Badge variant={detail.status === 'paid' ? 'success' : 'warning'}>{detail.status === 'paid' ? 'Pago' : 'A receber'}</Badge>
                    </div>
                  </li>
                ))}
              </ul>
            </section>
          )}
        </>
      )}
    </main>
  )
}
