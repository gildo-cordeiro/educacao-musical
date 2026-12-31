import { Banknote } from 'lucide-react'
import { useCallback, useEffect, useMemo, useState } from 'react'
import { EmptyState } from '../components/EmptyState'
import { ListSkeleton } from '../components/LoadingSkeletons'
import { ApiError } from '../api/apiClient'
import { MonthNav } from '../components/MonthNav'
import { useAuth } from '../auth/AuthProvider'
import { ReminderLink } from '../components/ReminderLink'
import { StatusPill } from '../components/StatusPill'
import { countByFilter, filterInvoices, summarize, type InvoiceFilter } from '../lib/invoiceSummary'
import { formatDate, formatMoney } from '../lib/money'
import { currentMonth, todayIso } from '../lib/months'
import { InvoicesGateway, type Invoice, type PaymentMethod } from './invoicesGateway'
import { PaymentModal } from './PaymentModal'
import { UndoPaymentModal } from './UndoPaymentModal'
import { Button } from '../components/ui/button'
import { listBox, listItems, listRow } from '../lib/utils'
import { Input } from '../components/ui/input'

const METHOD_LABEL: Record<PaymentMethod, string> = { pix: 'Pix', cash: 'Dinheiro', card: 'Cartão' }

const FILTERS: { value: InvoiceFilter; label: string }[] = [
  { value: 'all', label: 'Todas' },
  { value: 'overdue', label: 'Atrasada' },
  { value: 'due_soon', label: 'A vencer' },
  { value: 'open', label: 'Aberta' },
  { value: 'paid', label: 'Paga' },
]

function shortDate(isoDate: string): string {
  return formatDate(isoDate).slice(0, 5)
}

function failureText(failure: unknown, fallback: string): string {
  return failure instanceof ApiError ? failure.message : fallback
}

export function InvoicesPage() {
  const { api, profile, profileError, activeRole } = useAuth()
  const isOwner = activeRole === 'owner'
  const gateway = useMemo(() => new InvoicesGateway(api), [api])
  const [month, setMonth] = useState(currentMonth)
  const [invoices, setInvoices] = useState<Invoice[] | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [paying, setPaying] = useState<Invoice | null>(null)
  const [undoing, setUndoing] = useState<Invoice | null>(null)
  const [notice, setNotice] = useState<string | null>(null)
  const [filter, setFilter] = useState<InvoiceFilter>('all')
  const [search, setSearch] = useState('')

  const load = useCallback(async () => {
    setError(null)
    setInvoices(null)
    try {
      setInvoices(await gateway.list(month))
    } catch (failure) {
      setError(failureText(failure, 'Não foi possível carregar as mensalidades.'))
    }
  }, [gateway, month])

  useEffect(() => {
    if (profile) void load()
  }, [profile, load])

  async function pay(invoice: Invoice, paidOn: string, method: PaymentMethod, cardFee: number | null) {
    try {
      await gateway.recordPayment(invoice.id, paidOn, method, cardFee)
    } catch (failure) {
      return failureText(failure, 'Não foi possível registrar o pagamento.')
    }
    setPaying(null)
    setNotice(null)
    await load()
    return null
  }

  async function undo(invoice: Invoice) {
    try {
      const result = await gateway.undoPayment(invoice.id)
      setNotice(result.payoutKept ? 'O repasse ao professor já estava pago e foi mantido.' : null)
    } catch (failure) {
      return failureText(failure, 'Não foi possível desfazer o pagamento.')
    }
    setUndoing(null)
    await load()
    return null
  }

  const summary = useMemo(() => summarize(invoices ?? []), [invoices])
  const counts = useMemo(() => countByFilter(invoices ?? []), [invoices])
  const visible = useMemo(() => filterInvoices(invoices ?? [], filter, search), [invoices, filter, search])

  function paidInfo(invoice: Invoice): string | null {
    if (invoice.status !== 'paid' || !invoice.paymentMethod || !invoice.paidOn) return null
    return `${METHOD_LABEL[invoice.paymentMethod]} · ${shortDate(invoice.paidOn)}`
  }

  function actions(invoice: Invoice) {
    if (!isOwner) return null
    return invoice.status === 'paid' ? (
      <Button variant="secondary" onClick={() => setUndoing(invoice)}>
        Desfazer pagamento
      </Button>
    ) : (
      <div className="flex flex-wrap justify-end gap-2">
        <ReminderLink invoice={invoice} />
        <Button onClick={() => setPaying(invoice)}>Dar baixa</Button>
      </div>
    )
  }

  const cards = [
    { label: 'Previsto', value: summary.expected, tone: 'bg-surface' },
    { label: 'Recebido', value: summary.received, tone: 'bg-primary' },
    { label: 'Pendente', value: summary.pending, tone: 'bg-surface text-danger' },
    ...(isOwner ? [{ label: 'Fica para a escola', value: summary.schoolKeeps, tone: 'bg-surface' }] : []),
  ]

  return (
    <main className="flex flex-col gap-6 px-5 md:px-0">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <h1 className="m-0 font-display text-4xl font-medium tracking-tight md:text-5xl">{isOwner ? 'Mensalidades' : 'Mensalidades dos meus alunos'}</h1>
        <MonthNav month={month} onChange={setMonth} />
      </div>
      {profileError && (
        <p role="alert" className="text-danger">
          {profileError}
        </p>
      )}
      {error && (
        <p role="alert" className="text-danger">
          {error}
        </p>
      )}
      {notice && (
        <p role="status" className="text-muted-foreground">
          {notice}
        </p>
      )}
      {!error && !profileError && invoices === null && <ListSkeleton summary />}
      {invoices && (
        <>
          <section aria-label="Resumo do mês" className={`grid gap-3 md:gap-4 ${isOwner ? 'grid-cols-2 md:grid-cols-4' : 'grid-cols-3'}`}>
            {cards.map((card) => (
              <div key={card.label} className={`flex flex-col gap-1 rounded-2xl border border-line shadow-card p-4 md:px-5 ${card.tone}`}>
                <span className="text-sm font-medium text-muted-foreground">{card.label}</span>
                <span className="font-display text-2xl font-semibold whitespace-nowrap md:text-3xl">{formatMoney(card.value)}</span>
              </div>
            ))}
          </section>
          <div className="flex flex-wrap items-center gap-3">
            <Input
              type="search"
              aria-label="Buscar aluno"
              className="max-w-md flex-1 basis-60"
              value={search}
              onChange={(event) => setSearch(event.target.value)}
              placeholder="Buscar aluno"
            />
            <div className="flex flex-wrap gap-2" role="group" aria-label="Situação">
              {FILTERS.map((option) => (
                <Button
                  key={option.value}
                  variant="secondary"
                  aria-pressed={filter === option.value}
                  className="rounded-full px-4 text-sm font-medium aria-pressed:bg-primary aria-pressed:text-ink"
                  onClick={() => setFilter(option.value)}
                >
                  {option.label} ({counts[option.value]})
                </Button>
              ))}
            </div>
          </div>
          {invoices.length === 0 && (
          <EmptyState
            icon={Banknote}
            title="Nenhuma mensalidade neste mês"
            hint="Elas são geradas pelas matrículas ativas. Veja outro mês nas setas."
          />
        )}
          {invoices.length > 0 && visible.length === 0 && (
          <EmptyState
            icon={Banknote}
            title="Nenhuma mensalidade com esse filtro"
            hint="Mude a situação ou a busca."
            action={{ label: 'Limpar filtro', secondary: true, onClick: () => { setFilter('all'); setSearch('') } }}
          />
        )}
          {visible.length > 0 && (
            <div className={listBox}>
              <div className="hidden grid-cols-[minmax(0,2fr)_90px_110px_minmax(0,2fr)_200px] gap-4 px-6 py-3.5 text-xs font-semibold tracking-wider text-muted-foreground uppercase md:grid">
                <span>Aluno</span>
                <span>Vence</span>
                <span>Valor</span>
                <span>Situação</span>
                <span />
              </div>
              <ul className={listItems}>
                {visible.map((invoice) => (
                  <li
                    key={invoice.id}
                    className={`grid grid-cols-[minmax(0,1fr)_auto] gap-x-2 gap-y-1.5 p-3.5 md:grid-cols-[minmax(0,2fr)_90px_110px_minmax(0,2fr)_200px] md:items-center md:gap-4 md:px-6 md:py-3 ${listRow}`}
                  >
                    <div className="col-span-1 min-w-0">
                      <div className="text-base font-semibold">{invoice.studentName}</div>
                      <div className="text-[13px] text-muted-foreground md:text-sm">
                        {invoice.instrumentName}
                        <span className="md:hidden"> · vence {shortDate(invoice.dueDate)}</span>
                      </div>
                    </div>
                    <span className="hidden md:inline">{shortDate(invoice.dueDate)}</span>
                    <span className="col-start-2 row-start-1 text-right text-base font-semibold md:col-start-auto md:row-start-auto md:font-medium">{formatMoney(invoice.amount)}</span>
                    <div className="col-start-1 row-start-3 flex flex-wrap items-center gap-1.5 md:col-start-auto md:row-start-auto">
                      <StatusPill status={invoice.status} />
                      {paidInfo(invoice) && <span className="text-[13px] text-muted-foreground">{paidInfo(invoice)}</span>}
                    </div>
                    <div className="col-start-2 row-start-3 flex justify-end md:col-start-auto md:row-start-auto">{actions(invoice)}</div>
                  </li>
                ))}
              </ul>
            </div>
          )}
        </>
      )}
      {paying && (
        <PaymentModal
          invoice={paying}
          today={todayIso()}
          onSubmit={(paidOn, method, cardFee) => pay(paying, paidOn, method, cardFee)}
          onClose={() => setPaying(null)}
        />
      )}
      {undoing && <UndoPaymentModal invoice={undoing} onConfirm={() => undo(undoing)} onClose={() => setUndoing(null)} />}
    </main>
  )
}
