import { CalendarDays } from 'lucide-react'
import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import { Link } from 'react-router'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { EmailNoticeCard } from '../components/EmailNoticeCard'
import { NotificationsCard } from '../components/NotificationsCard'
import { EmptyState } from '../components/EmptyState'
import { ListSkeleton } from '../components/LoadingSkeletons'
import { Badge } from '../components/ui/badge'
import { Button } from '../components/ui/button'
import { alertText, attentionBadge, firstName, greeting, hourLabel, plural } from '../lib/home'
import { formatMoney } from '../lib/money'
import { listBox, listItems, listRow } from '../lib/utils'
import { HomeGateway, type HomeSummary } from './homeGateway'

const CARD = 'flex flex-col gap-1 rounded-2xl border border-line bg-surface p-4 shadow-card'

function Stat({ label, value, hint, hintTo, alert = false }: { label: string; value: number; hint?: string; hintTo?: string; alert?: boolean }) {
  return (
    <div className={CARD}>
      <span className="text-[13px] text-muted-foreground">{label}</span>
      <span className={`text-3xl font-bold tabular-nums ${alert ? 'text-danger' : ''}`}>{value}</span>
      {!hint ? null : hintTo ? (
        <Link to={hintTo} className="text-[13px] text-muted-foreground no-underline hover:underline">
          {hint}
        </Link>
      ) : (
        <span className="text-[13px] text-muted-foreground">{hint}</span>
      )}
    </div>
  )
}

function longDate(isoDate: string): string {
  const text = new Intl.DateTimeFormat('pt-BR', { weekday: 'long', day: 'numeric', month: 'long', timeZone: 'UTC' }).format(new Date(`${isoDate}T00:00:00Z`))
  return text.charAt(0).toUpperCase() + text.slice(1)
}

export function HomePage() {
  const { api, profile, activeRole } = useAuth()
  const gateway = useMemo(() => new HomeGateway(api), [api])
  const [summary, setSummary] = useState<HomeSummary | null>(null)
  const [error, setError] = useState<string | null>(null)

  const latest = useRef(0)

  const load = useCallback(async () => {
    const attempt = ++latest.current
    setError(null)
    setSummary(null)
    try {
      const loaded = await gateway.summary()
      if (attempt === latest.current) setSummary(loaded)
    } catch (failure) {
      if (attempt === latest.current) setError(failure instanceof ApiError ? failure.message : 'Não foi possível carregar a tela inicial.')
    }
  }, [gateway])

  useEffect(() => {
    if (profile) void load()
  }, [profile, activeRole, load])

  const isOwner = activeRole === 'owner'
  const money = summary?.money ?? null
  const banner = money ? alertText(money.overdue.count, money.dueToday.count) : null
  const agenda = useMemo(() => {
    if (!summary) return []
    const trials = summary.trials.map((trial) => ({
      key: `t${trial.id}`,
      time: trial.time,
      title: 'Aula experimental',
      detail: [trial.name, trial.instrumentName, trial.teacherName].filter(Boolean).join(' · '),
      badge: 'Agendada',
      to: '/interessados',
    }))
    const lessons = summary.lessons.map((lesson) => ({
      key: `l${lesson.id}`,
      time: lesson.startTime,
      title: `Aula, ${plural(lesson.students, 'aluno', 'alunos')}`,
      detail: isOwner ? `${lesson.roomName} · ${lesson.teacherName}` : lesson.roomName,
      badge: null,
      to: null,
    }))
    return [...trials, ...lessons].sort((a, b) => a.time.localeCompare(b.time))
  }, [summary, isOwner])

  return (
    <main className="flex flex-col gap-6 px-5 md:px-0">
      <div>
        <h1 className="m-0 font-display text-4xl font-medium tracking-tight md:text-5xl">
          {greeting(new Date().getHours())}, {profile ? firstName(profile.name) : ''}
        </h1>
        {summary && <p className="mt-1.5 mb-0 text-muted-foreground">{longDate(summary.date)}.</p>}
      </div>
      <EmailNoticeCard />
      <NotificationsCard teacher={!isOwner} />
      {error && (
        <div role="alert" className="flex flex-wrap items-center gap-3 text-danger">
          {error}
          <Button variant="secondary" onClick={() => void load()}>
            Tentar de novo
          </Button>
        </div>
      )}
      {!error && !summary && <ListSkeleton summary />}
      {summary && banner && (
        <div className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-line bg-primary/25 px-4 py-3 shadow-card">
          <span className="font-semibold">{banner}.</span>
          <Button asChild>
            <Link to="/mensalidades">Ver mensalidades</Link>
          </Button>
        </div>
      )}
      {summary && (
        <div className="grid grid-cols-2 gap-3 md:grid-cols-4 md:gap-4">
          {money && (
            <>
              <Stat label="Atrasadas" value={money.overdue.count} hint={formatMoney(money.overdue.total)} alert={money.overdue.count > 0} />
              <Stat label="Vencem hoje" value={money.dueToday.count} hint={formatMoney(money.dueToday.total)} />
              <Stat label="Repasses a pagar" value={money.payoutsToPay.count} hint={formatMoney(money.payoutsToPay.total)} />
            </>
          )}
          <Stat label="Aulas hoje" value={summary.lessons.length} hint={summary.trials.length > 0 ? plural(summary.trials.length, 'aula experimental', 'aulas experimentais') : undefined} hintTo={summary.trials.length > 0 ? '/interessados' : undefined} />
        </div>
      )}
      {summary && (
        <div className="grid gap-6 md:grid-cols-[1.4fr_1fr]">
          {isOwner && (
            <section className="flex flex-col gap-2.5">
              <h2 className="m-0 text-[15px] font-bold">Precisa de atenção</h2>
              {summary.attention.length === 0 ? (
                <EmptyState icon={CalendarDays} title="Tudo em dia" hint="Nenhuma mensalidade atrasada nem repasse a pagar." />
              ) : (
                <div className={listBox}>
                  <ul className={listItems}>
                    {summary.attention.map((item, index) => {
                      const badge = attentionBadge(item)
                      return (
                        <li key={`${item.kind}${index}`} className={`flex items-center justify-between gap-3 p-3.5 md:px-5 ${listRow}`}>
                          <Link to={item.kind === 'payout' ? '/repasses' : '/mensalidades'} className="min-w-0 flex-1 no-underline">
                            <span className="block font-semibold">{item.title}</span>
                            <span className="block text-[13px] text-muted-foreground">
                              {item.detail} · {formatMoney(item.amount)}
                            </span>
                          </Link>
                          {badge && <Badge variant={badge.late ? 'danger' : 'warning'}>{badge.text}</Badge>}
                        </li>
                      )
                    })}
                  </ul>
                </div>
              )}
            </section>
          )}
          <section className={`flex flex-col gap-2.5 ${isOwner ? '' : 'md:col-span-2'}`}>
            <h2 className="m-0 text-[15px] font-bold">Hoje</h2>
            {agenda.length === 0 ? (
              <EmptyState icon={CalendarDays} title="Nenhuma aula hoje" hint="Quando houver aulas ou aulas experimentais, elas aparecem aqui." />
            ) : (
              <div className={listBox}>
                <ul className={listItems}>
                  {agenda.map((entry) => (
                    <li key={entry.key} className={`flex items-center gap-3 p-3.5 md:px-5 ${listRow}`}>
                      <span className="w-12 shrink-0 font-bold">{hourLabel(entry.time)}</span>
                      {entry.to ? (
                        <Link to={entry.to} className="min-w-0 flex-1 no-underline">
                          <span className="block font-semibold">{entry.title}</span>
                          <span className="block text-[13px] text-muted-foreground">{entry.detail}</span>
                        </Link>
                      ) : (
                        <span className="min-w-0 flex-1">
                          <span className="block font-semibold">{entry.title}</span>
                          <span className="block text-[13px] text-muted-foreground">{entry.detail}</span>
                        </span>
                      )}
                      {entry.badge && <Badge variant="warning">{entry.badge}</Badge>}
                    </li>
                  ))}
                  <li className="p-3.5 text-center md:px-5">
                    <Link to="/aulas" className="font-semibold">
                      Ver agenda completa
                    </Link>
                  </li>
                </ul>
              </div>
            )}
          </section>
        </div>
      )}
    </main>
  )
}
