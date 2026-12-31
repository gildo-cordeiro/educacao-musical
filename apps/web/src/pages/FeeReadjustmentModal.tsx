import { useEffect, useMemo, useState } from 'react'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { Modal } from '../components/Modal'
import { Button } from '../components/ui/button'
import { Checkbox } from '../components/ui/checkbox'
import { Label } from '../components/ui/label'
import { NativeSelect } from '../components/ui/native-select'
import { plural } from '../lib/catalogStats'
import { groupFeeDifferences, monthlyIncrease, readjustmentMonths } from '../lib/feeReadjustment'
import { formatMoney } from '../lib/money'
import { currentMonth } from '../lib/months'
import { stackedField } from '../lib/utils'
import { EnrollmentsGateway, type FeeDifference, type FeeReadjustmentSummary } from './enrollmentsGateway'

interface FeeReadjustmentModalProps {
  differences: FeeDifference[]
  onDone: () => void
  onClose: () => void
}

export function FeeReadjustmentModal({ differences, onDone, onClose }: FeeReadjustmentModalProps) {
  const { api } = useAuth()
  const gateway = useMemo(() => new EnrollmentsGateway(api), [api])
  const groups = useMemo(() => groupFeeDifferences(differences), [differences])
  const months = useMemo(() => readjustmentMonths(currentMonth()), [])
  const [month, setMonth] = useState(months[1]?.value ?? '')
  const [chosen, setChosen] = useState<string[]>(() => groups.filter((group) => group.preselected).map((group) => group.key))
  const [summary, setSummary] = useState<FeeReadjustmentSummary | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)

  const ids = useMemo(
    () => groups.filter((group) => chosen.includes(group.key)).flatMap((group) => group.members.map((member) => member.enrollmentId)),
    [groups, chosen],
  )

  useEffect(() => {
    let current = true
    setSummary(null)
    setError(null)
    if (ids.length === 0) return
    gateway
      .previewReadjustment(month, ids)
      .then((result) => current && setSummary(result))
      .catch((failure: unknown) => current && setError(failure instanceof ApiError ? failure.message : 'Não foi possível calcular o resumo.'))
    return () => {
      current = false
    }
  }, [gateway, month, ids])

  function toggle(key: string) {
    setError(null)
    setChosen((current) => (current.includes(key) ? current.filter((item) => item !== key) : [...current, key]))
  }

  async function confirm() {
    setSaving(true)
    setError(null)
    try {
      await gateway.readjustFees(month, ids)
      onDone()
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : 'Não foi possível reajustar as mensalidades.')
      setSaving(false)
    }
  }

  const monthLabel = months.find((item) => item.value === month)?.label.toLowerCase() ?? ''

  return (
    <Modal title="Reajustar mensalidades" subtitle="Aplica o preço atual do plano às matrículas ativas." onClose={onClose}>
      <div className="flex flex-col gap-4">
        <Label className={stackedField}>
          Valer a partir de
          <NativeSelect value={month} onChange={(event) => setMonth(event.target.value)}>
            {months.map((item) => (
              <option key={item.value} value={item.value}>
                {item.label}
              </option>
            ))}
          </NativeSelect>
          <span className="text-[13px] text-muted-foreground">Cobranças pagas e de meses anteriores não mudam.</span>
        </Label>
        <ul className="m-0 flex list-none flex-col gap-2 p-0">
          {groups.map((group) => (
            <li key={group.key}>
              <Label className="items-start gap-3 rounded-xl border border-line p-3 font-normal shadow-card">
                <Checkbox checked={chosen.includes(group.key)} onCheckedChange={() => toggle(group.key)} className="mt-0.5" />
                <span className="flex flex-col gap-0.5">
                  <span>
                    <span className="font-semibold">{group.planName}</span> · {group.instrumentNames.join(', ')}
                  </span>
                  <span className="text-[13px] text-muted-foreground">
                    {plural(group.members.length, 'matrícula', 'matrículas')}
                    {group.members.length === 1 && ` · ${group.members[0]?.studentName}`}
                  </span>
                  <span>
                    <span className="text-danger-ink line-through">{formatMoney(group.currentFee)}</span> →{' '}
                    <span className="font-semibold">{formatMoney(group.planFee)}</span>{' '}
                    <span className="font-semibold text-success">
                      {monthlyIncrease(group) >= 0 ? '+ ' : '- '}
                      {formatMoney(Math.abs(monthlyIncrease(group)))} por mês
                    </span>
                  </span>
                  {!group.preselected && (
                    <span className="text-[13px] text-muted-foreground">Parece um valor combinado à parte; vem desmarcado.</span>
                  )}
                </span>
              </Label>
            </li>
          ))}
        </ul>
        <div className="flex flex-col gap-1 rounded-xl bg-neutral-soft p-3 text-sm" aria-live="polite">
          <span className="font-semibold">Resumo</span>
          {ids.length === 0 && <span>Escolha ao menos um grupo de matrículas.</span>}
          {ids.length > 0 && !summary && !error && <span>Calculando...</span>}
          {summary && (
            <>
              <span>
                {plural(summary.enrollments, 'matrícula', 'matrículas')} · {plural(summary.openInvoices, 'cobrança em aberto', 'cobranças em aberto')} de{' '}
                {monthLabel} em diante {summary.openInvoices === 1 ? 'será atualizada' : 'serão atualizadas'}
              </span>
              <span>
                Mensalidades por mês: {formatMoney(summary.monthlyBefore)} → <b>{formatMoney(summary.monthlyAfter)}</b>
              </span>
              <span className="font-semibold text-success">
                {summary.paidInvoicesKept > 0
                  ? `${plural(summary.paidInvoicesKept, 'cobrança já paga fica', 'cobranças já pagas ficam')} como ${summary.paidInvoicesKept === 1 ? 'está' : 'estão'}.`
                  : 'Cobranças pagas e de meses anteriores ficam como estão.'}
              </span>
            </>
          )}
        </div>
        {error && (
          <p role="alert" className="text-danger">
            {error}
          </p>
        )}
        <div className="flex justify-end gap-3">
          <Button type="button" variant="ghost" onClick={onClose}>
            Cancelar
          </Button>
          <Button type="button" disabled={saving || ids.length === 0 || !summary} onClick={confirm}>
            Reajustar {plural(ids.length, 'matrícula', 'matrículas')}
          </Button>
        </div>
      </div>
    </Modal>
  )
}
