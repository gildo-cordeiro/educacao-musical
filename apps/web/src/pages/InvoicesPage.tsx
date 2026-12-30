import { useCallback, useEffect, useMemo, useState } from 'react'
import { ApiError } from '../api/apiClient'
import { MonthNav } from '../components/MonthNav'
import { useAuth } from '../auth/AuthProvider'
import { StatusPill } from '../components/StatusPill'
import { countByFilter, filterInvoices, summarize, type InvoiceFilter } from '../lib/invoiceSummary'
import { formatDate, formatMoney } from '../lib/money'
import { currentMonth, todayIso } from '../lib/months'
import { InvoicesGateway, type Invoice, type PaymentMethod } from './invoicesGateway'
import { PaymentModal } from './PaymentModal'
import { UndoPaymentModal } from './UndoPaymentModal'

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
  const { api, profile, profileError } = useAuth()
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
    return invoice.status === 'paid' ? (
      <button
        className="min-h-11 rounded-xl border-[1.5px] border-ink bg-surface px-4 text-[15px]"
        onClick={() => setUndoing(invoice)}
      >
        Desfazer pagamento
      </button>
    ) : (
      <button
        className="min-h-11 rounded-xl border-[1.5px] border-ink bg-primary px-5 text-[15px] font-semibold"
        onClick={() => setPaying(invoice)}
      >
        Dar baixa
      </button>
    )
  }

  const cards = [
    { label: 'Previsto', value: summary.expected, tone: 'bg-surface' },
    { label: 'Recebido', value: summary.received, tone: 'bg-primary' },
    { label: 'Pendente', value: summary.pending, tone: 'bg-surface text-danger' },
    { label: 'Fica para a escola', value: summary.schoolKeeps, tone: 'bg-surface' },
  ]

  return (
    <main className="flex flex-col gap-6 px-5 md:px-0">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <h1 className="m-0 font-display text-4xl font-medium tracking-tight md:text-5xl">Mensalidades</h1>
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
      {!error && !profileError && invoices === null && <p className="text-muted-foreground">Carregando...</p>}
      {invoices && (
        <>
          <section aria-label="Resumo do mês" className="grid grid-cols-2 gap-3 md:grid-cols-4 md:gap-4">
            {cards.map((card) => (
              <div key={card.label} className={`flex flex-col gap-1 rounded-2xl border-[1.5px] border-ink p-4 md:px-5 ${card.tone}`}>
                <span className="text-sm font-medium text-muted-foreground">{card.label}</span>
                <span className="font-display text-2xl font-semibold whitespace-nowrap md:text-3xl">{formatMoney(card.value)}</span>
              </div>
            ))}
          </section>
          <div className="flex flex-wrap items-center gap-3">
            <label className="flex min-h-11 max-w-md flex-1 basis-60 items-center gap-2 rounded-xl border-[1.5px] border-ink bg-surface px-3.5">
              <span className="sr-only">Buscar aluno</span>
              <input
                type="search"
                value={search}
                onChange={(event) => setSearch(event.target.value)}
                placeholder="Buscar aluno"
                className="min-w-0 flex-1 bg-transparent text-[15px] outline-none"
              />
            </label>
            <div className="flex flex-wrap gap-2" role="group" aria-label="Situação">
              {FILTERS.map((option) => (
                <button
                  key={option.value}
                  aria-pressed={filter === option.value}
                  className="min-h-11 rounded-full border-[1.5px] border-ink bg-surface px-4 text-sm font-medium whitespace-nowrap aria-pressed:bg-ink aria-pressed:text-background"
                  onClick={() => setFilter(option.value)}
                >
                  {option.label} ({counts[option.value]})
                </button>
              ))}
            </div>
          </div>
          {invoices.length === 0 && <p className="text-muted-foreground">Nenhuma mensalidade neste mês.</p>}
          {invoices.length > 0 && visible.length === 0 && <p className="text-muted-foreground">Nenhuma mensalidade com esse filtro.</p>}
          {visible.length > 0 && (
            <div className="overflow-hidden rounded-2xl border-[1.5px] border-ink bg-surface">
              <div className="hidden grid-cols-[minmax(0,2fr)_90px_110px_minmax(0,2fr)_200px] gap-4 px-6 py-3.5 text-xs font-semibold tracking-wider text-muted-foreground uppercase md:grid">
                <span>Aluno</span>
                <span>Vence</span>
                <span>Valor</span>
                <span>Situação</span>
                <span />
              </div>
              <ul className="m-0 list-none p-0">
                {visible.map((invoice) => (
                  <li
                    key={invoice.id}
                    className="flex flex-col gap-2 border-t border-ink/15 px-4 py-3 first:border-t-0 md:grid md:grid-cols-[minmax(0,2fr)_90px_110px_minmax(0,2fr)_200px] md:items-center md:gap-4 md:px-6 md:first:border-t"
                  >
                    <div>
                      <div className="text-base font-semibold">{invoice.studentName}</div>
                      <div className="text-sm text-muted-foreground">{invoice.instrumentName}</div>
                    </div>
                    <span>
                      <span className="text-sm text-muted-foreground md:hidden">Vence </span>
                      {shortDate(invoice.dueDate)}
                    </span>
                    <span className="font-medium">{formatMoney(invoice.amount)}</span>
                    <div className="flex flex-wrap items-center gap-1.5">
                      <StatusPill status={invoice.status} />
                      {paidInfo(invoice) && <span className="text-[13px] text-muted-foreground">{paidInfo(invoice)}</span>}
                    </div>
                    <div className="flex justify-end">{actions(invoice)}</div>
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
