import { useCallback, useEffect, useMemo, useState } from 'react'
import { ApiError } from '../api/apiClient'
import { MonthNav } from '../components/MonthNav'
import { useAuth } from '../auth/AuthProvider'
import { formatDate, formatMoney } from '../lib/money'
import { currentMonth, todayIso } from '../lib/months'
import { InvoicesGateway, type Invoice, type PaymentMethod } from './invoicesGateway'
import { PaymentModal } from './PaymentModal'
import { UndoPaymentModal } from './UndoPaymentModal'

const STATUS_LABEL: Record<Invoice['status'], string> = {
  paid: 'Paga',
  overdue: 'Atrasada',
  due_soon: 'Vence em breve',
  open: 'Em aberto',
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
    <main className="flex max-w-3xl flex-col gap-4 px-5 md:px-0">
      <h1 className="m-0 font-display text-4xl font-medium tracking-tight">Mensalidades</h1>
      <MonthNav month={month} onChange={setMonth} />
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
        <p role="status" className="text-muted">
          {notice}
        </p>
      )}
      {!error && !profileError && invoices === null && <p className="text-muted">Carregando...</p>}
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
