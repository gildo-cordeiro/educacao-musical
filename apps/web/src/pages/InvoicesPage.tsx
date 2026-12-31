import { ArrowDown, ArrowUp, ArrowUpDown, Banknote } from 'lucide-react'
import { useCallback, useEffect, useMemo, useState } from 'react'
import { EmptyState } from '../components/EmptyState'
import { ListSkeleton } from '../components/LoadingSkeletons'
import { ApiError } from '../api/apiClient'
import { MonthNav } from '../components/MonthNav'
import { useAuth } from '../auth/AuthProvider'
import { ReminderLink } from '../components/ReminderLink'
import { StatusPill } from '../components/StatusPill'
import {
  DEFAULT_SORT,
  countByFilter,
  filterInvoices,
  instrumentsOf,
  matchesCriteria,
  sortInvoices,
  summarize,
  type InvoiceFilter,
  type InvoiceSort,
  type InvoiceSortKey,
} from '../lib/invoiceSummary'
import { formatDate, formatMoney } from '../lib/money'
import { plural } from '../lib/catalogStats'
import { currentMonth, todayIso } from '../lib/months'
import { InvoicesGateway, type Invoice, type PaymentMethod } from './invoicesGateway'
import { PaymentModal } from './PaymentModal'
import { UndoPaymentModal } from './UndoPaymentModal'
import { Button } from '../components/ui/button'
import { listBox, listItems, listRow } from '../lib/utils'
import { Input } from '../components/ui/input'
import { NativeSelect, NativeSelectOption } from '../components/ui/native-select'

const METHOD_LABEL: Record<PaymentMethod, string> = { pix: 'Pix', cash: 'Dinheiro', card: 'Cartão' }

const FILTERS: { value: InvoiceFilter; label: string }[] = [
  { value: 'all', label: 'Todas' },
  { value: 'overdue', label: 'Atrasada' },
  { value: 'due_soon', label: 'A vencer' },
  { value: 'open', label: 'Aberta' },
  { value: 'paid', label: 'Paga' },
]

const SORT_LABEL: Record<InvoiceSortKey, string> = {
  situation: 'Situação',
  student: 'Aluno',
  due: 'Vencimento',
  amount: 'Valor',
}

const FIRST_DIRECTION: Record<InvoiceSortKey, InvoiceSort['direction']> = {
  situation: 'asc',
  student: 'asc',
  due: 'asc',
  amount: 'desc',
}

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
  const [instrument, setInstrument] = useState('')
  const [method, setMethod] = useState('')
  const [sort, setSort] = useState<InvoiceSort>(DEFAULT_SORT)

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

  async function pay(invoice: Invoice, paidOn: string, paymentMethod: PaymentMethod, cardFee: number | null) {
    try {
      await gateway.recordPayment(invoice.id, paidOn, paymentMethod, cardFee)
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
  const instruments = useMemo(() => instrumentsOf(invoices ?? []), [invoices])
  const counts = useMemo(
    () => countByFilter((invoices ?? []).filter((invoice) => matchesCriteria(invoice, { search, instrument, method }))),
    [invoices, search, instrument, method],
  )
  const visible = useMemo(
    () => sortInvoices(filterInvoices(invoices ?? [], filter, search, { instrument, method }), sort),
    [invoices, filter, search, instrument, method, sort],
  )
  const visibleTotal = useMemo(() => summarize(visible).expected, [visible])
  const filtering = filter !== 'all' || search !== '' || instrument !== '' || method !== ''

  function clearFilters() {
    setFilter('all')
    setSearch('')
    setInstrument('')
    setMethod('')
  }

  function sortBy(key: InvoiceSortKey) {
    setSort((current) =>
      current.key === key
        ? { key, direction: current.direction === 'asc' ? 'desc' : 'asc' }
        : { key, direction: FIRST_DIRECTION[key] },
    )
  }

  function sortHeader(key: InvoiceSortKey, className = '') {
    const active = sort.key === key
    const Arrow = !active ? ArrowUpDown : sort.direction === 'asc' ? ArrowUp : ArrowDown
    return (
      <button
        type="button"
        onClick={() => sortBy(key)}
        aria-label={`Ordenar por ${SORT_LABEL[key].toLowerCase()}`}
        className={`-mx-2 inline-flex cursor-pointer items-center gap-1 rounded-md px-2 py-1 text-xs font-semibold tracking-wider uppercase transition-colors hover:bg-ink/[.06] hover:text-foreground ${active ? 'text-foreground' : 'text-muted-foreground'} ${className}`}
      >
        {SORT_LABEL[key]}
        <Arrow aria-hidden className={`size-3.5 ${active ? '' : 'opacity-40'}`} />
      </button>
    )
  }

  function paidInfo(invoice: Invoice): string | null {
    if (invoice.status !== 'paid' || !invoice.paymentMethod || !invoice.paidOn) return null
    return `${METHOD_LABEL[invoice.paymentMethod]} · ${shortDate(invoice.paidOn)}`
  }

  function actions(invoice: Invoice) {
    if (!isOwner) return null
    return invoice.status === 'paid' ? (
      <Button variant="secondary" size="sm" onClick={() => setUndoing(invoice)}>
        Desfazer pagamento
      </Button>
    ) : (
      <div className="flex flex-wrap items-center justify-end gap-2">
        <ReminderLink invoice={invoice} size="sm" />
        <Button size="sm" onClick={() => setPaying(invoice)}>
          Dar baixa
        </Button>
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
        <MonthNav
          month={month}
          onChange={(next) => {
            clearFilters()
            setMonth(next)
          }}
        />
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
          <div className="flex flex-col gap-3">
            <div className="flex flex-wrap items-center gap-3">
              <Input
                type="search"
                aria-label="Buscar aluno"
                className="max-w-md flex-1 basis-60"
                value={search}
                onChange={(event) => setSearch(event.target.value)}
                placeholder="Buscar aluno"
              />
              <div className="basis-[calc(50%-0.375rem)] sm:basis-52">
                <NativeSelect aria-label="Instrumento" value={instrument} onChange={(event) => setInstrument(event.target.value)}>
                  <NativeSelectOption value="">Instrumento</NativeSelectOption>
                  {instruments.map((name) => (
                    <NativeSelectOption key={name} value={name}>
                      {name}
                    </NativeSelectOption>
                  ))}
                </NativeSelect>
              </div>
              <div className="basis-[calc(50%-0.375rem)] sm:basis-56">
                <NativeSelect aria-label="Forma de pagamento" value={method} onChange={(event) => setMethod(event.target.value)}>
                  <NativeSelectOption value="">Pagamento</NativeSelectOption>
                  {(Object.keys(METHOD_LABEL) as PaymentMethod[]).map((value) => (
                    <NativeSelectOption key={value} value={value}>
                      {METHOD_LABEL[value]}
                    </NativeSelectOption>
                  ))}
                </NativeSelect>
              </div>
              <div className="basis-full md:hidden">
                <NativeSelect
                  aria-label="Ordenar por"
                  value={`${sort.key}:${sort.direction}`}
                  onChange={(event) => {
                    const [key, direction] = event.target.value.split(':') as [InvoiceSortKey, InvoiceSort['direction']]
                    setSort({ key, direction })
                  }}
                >
                  <NativeSelectOption value="situation:asc">Ordenar: pendentes primeiro</NativeSelectOption>
                  <NativeSelectOption value="situation:desc">Ordenar: pendentes por último</NativeSelectOption>
                  <NativeSelectOption value="due:asc">Ordenar: vencimento mais próximo</NativeSelectOption>
                  <NativeSelectOption value="due:desc">Ordenar: vencimento mais distante</NativeSelectOption>
                  <NativeSelectOption value="student:asc">Ordenar: aluno de A a Z</NativeSelectOption>
                  <NativeSelectOption value="student:desc">Ordenar: aluno de Z a A</NativeSelectOption>
                  <NativeSelectOption value="amount:desc">Ordenar: maior valor</NativeSelectOption>
                  <NativeSelectOption value="amount:asc">Ordenar: menor valor</NativeSelectOption>
                </NativeSelect>
              </div>
            </div>
            <div className="flex flex-wrap items-center justify-between gap-3">
              <div className="-mx-5 flex gap-2 overflow-x-auto px-5 pb-1 md:mx-0 md:flex-wrap md:overflow-visible md:px-0 md:pb-0" role="group" aria-label="Situação">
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
              {filtering && (
                <Button variant="ghost" size="sm" className="font-medium" onClick={clearFilters}>
                  Limpar filtros
                </Button>
              )}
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
            hint="Mude a situação, o instrumento ou a busca."
            action={{ label: 'Limpar filtros', secondary: true, onClick: clearFilters }}
          />
        )}
          {visible.length > 0 && (
            <div className={listBox}>
              <div className="hidden grid-cols-[minmax(0,2fr)_110px_110px_minmax(0,2fr)_240px] gap-4 px-6 py-3.5 text-xs font-semibold tracking-wider text-muted-foreground uppercase md:grid">
                {sortHeader('student')}
                {sortHeader('due')}
                <div className="flex justify-end">{sortHeader('amount', 'flex-row-reverse')}</div>
                {sortHeader('situation')}
                <span />
              </div>
              <ul className={listItems}>
                {visible.map((invoice) => (
                  <li
                    key={invoice.id}
                    className={`grid grid-cols-[minmax(0,1fr)_auto] gap-x-2 gap-y-1.5 p-3.5 md:grid-cols-[minmax(0,2fr)_110px_110px_minmax(0,2fr)_240px] md:items-center md:gap-4 md:px-6 md:py-3 ${listRow}`}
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
          {visible.length > 0 && (
            <p role="status" className="m-0 px-1 text-sm text-muted-foreground md:px-6">
              {filtering ? `Mostrando ${visible.length} de ${invoices.length}` : plural(invoices.length, 'mensalidade', 'mensalidades')} · {formatMoney(visibleTotal)} no total
            </p>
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
