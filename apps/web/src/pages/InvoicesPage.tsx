import { useCallback, useEffect, useMemo, useState } from 'react'
import { ApiError } from '../api/apiClient'
import { Logo } from '../components/Logo'
import { useAuth } from '../auth/AuthProvider'
import { formatDate, formatMoney } from '../lib/money'
import { InvoicesGateway, type Invoice, type PaymentMethod } from './invoicesGateway'
import { PaymentModal } from './PaymentModal'
import { UndoPaymentModal } from './UndoPaymentModal'

const STATUS_LABEL: Record<Invoice['status'], string> = {
  paid: 'Paga',
  overdue: 'Atrasada',
  due_soon: 'Vence em breve',
  open: 'Em aberto',
}

function currentMonth(): string {
  const now = new Date()
  return `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-01`
}

function todayIso(): string {
  const now = new Date()
  return `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(now.getDate()).padStart(2, '0')}`
}

function failureText(failure: unknown, fallback: string): string {
  return failure instanceof ApiError ? failure.message : fallback
}

function shiftMonth(month: string, delta: number): string {
  const [year = 0, mon = 1] = month.split('-').map(Number)
  const date = new Date(year, mon - 1 + delta, 1)
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-01`
}

function monthTitle(month: string): string {
  const [year = 0, mon = 1] = month.split('-').map(Number)
  return new Intl.DateTimeFormat('pt-BR', { month: 'long', year: 'numeric' }).format(new Date(year, mon - 1, 1))
}

export function InvoicesPage() {
  const { api, profile, signOut } = useAuth()
  const gateway = useMemo(() => new InvoicesGateway(api), [api])
  const [month, setMonth] = useState(currentMonth)
  const [invoices, setInvoices] = useState<Invoice[] | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [paying, setPaying] = useState<Invoice | null>(null)
  const [undoing, setUndoing] = useState<Invoice | null>(null)
  const [notice, setNotice] = useState<string | null>(null)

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

  return (
    <main className="mx-auto flex max-w-3xl flex-col gap-4 p-4">
      <header className="flex items-center justify-between">
        <Logo size={32} />
        <button className="text-muted underline" onClick={() => void signOut()}>
          Sair
        </button>
      </header>
      <h1 className="m-0 font-display text-4xl font-medium tracking-tight">Mensalidades</h1>
      <nav className="flex items-center justify-between rounded-xl border-[1.5px] border-ink bg-surface p-2" aria-label="Mês">
        <button aria-label="Mês anterior" className="px-3 py-1" onClick={() => setMonth(shiftMonth(month, -1))}>
          ‹
        </button>
        <span className="first-letter:uppercase">{monthTitle(month)}</span>
        <button aria-label="Próximo mês" className="px-3 py-1" onClick={() => setMonth(shiftMonth(month, 1))}>
          ›
        </button>
      </nav>
      {error && (
        <p role="alert" className="text-danger">
          {error}
        </p>
      )}
      {notice && (
        <p role="status" className="text-muted">
          {notice}
        </p>
      )}
      {!error && invoices === null && <p className="text-muted">Carregando...</p>}
      {invoices?.length === 0 && <p className="text-muted">Nenhuma mensalidade neste mês.</p>}
      <ul className="flex flex-col gap-2">
        {invoices?.map((invoice) => (
          <li key={invoice.id} className="rounded-2xl border-[1.5px] border-ink bg-surface p-4">
            <div className="flex justify-between gap-2">
              <strong>{invoice.studentName}</strong>
              <span>{formatMoney(invoice.amount)}</span>
            </div>
            <div className="text-sm text-muted">
              {invoice.instrumentName} · vence em {formatDate(invoice.dueDate)} · {STATUS_LABEL[invoice.status]}
            </div>
            <div className="mt-2">
              {invoice.status === 'paid' ? (
                <button className="underline" onClick={() => setUndoing(invoice)}>
                  Desfazer pagamento
                </button>
              ) : (
                <button className="underline" onClick={() => setPaying(invoice)}>
                  Registrar pagamento
                </button>
              )}
            </div>
          </li>
        ))}
      </ul>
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
