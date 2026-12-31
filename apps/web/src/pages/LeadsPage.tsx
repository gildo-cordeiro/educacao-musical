import { Plus, UserPlus } from 'lucide-react'
import { useCallback, useEffect, useMemo, useState } from 'react'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { EmptyState } from '../components/EmptyState'
import { ListSkeleton } from '../components/LoadingSkeletons'
import { Badge } from '../components/ui/badge'
import { Button } from '../components/ui/button'
import { LEAD_LABELS, LEAD_VARIANTS, leadSummary, schoolToday, trialText, trialTime, upcomingTrials, whatsAppUrl, type Lead, type LeadStatus } from '../lib/leads'
import { listBox, listItems, listRow } from '../lib/utils'
import { CatalogGateway, type TeacherOption } from './catalogGateway'
import { EnrollmentFormModal } from './EnrollmentFormModal'
import { EnrollmentsGateway, type SaveEnrollment } from './enrollmentsGateway'
import { LeadFormModal } from './LeadFormModal'
import { LeadResultModal } from './LeadResultModal'
import { LeadsGateway, type SaveLead } from './leadsGateway'
import { StudentFormModal } from './StudentFormModal'
import { StudentsGateway, type SaveStudent } from './studentsGateway'
import type { InstrumentOption } from '../lib/enrollmentForm'

type Dialog =
  | { kind: 'form'; lead: Lead | null }
  | { kind: 'result'; lead: Lead }
  | { kind: 'student'; lead: Lead }
  | { kind: 'enroll'; lead: Lead; studentId: number }

function failureText(failure: unknown, fallback: string): string {
  return failure instanceof ApiError ? failure.message : fallback
}

export function LeadsPage() {
  const { api, profile, activeRole, can } = useAuth()
  const isOwner = activeRole === 'owner'
  const canManage = can('leads_manage')
  const canConvert = canManage && can('students_manage')
  const canResult = can('trial_result')
  const leadsGateway = useMemo(() => new LeadsGateway(api), [api])
  const studentsGateway = useMemo(() => new StudentsGateway(api), [api])
  const enrollmentsGateway = useMemo(() => new EnrollmentsGateway(api), [api])
  const catalog = useMemo(() => new CatalogGateway(api), [api])
  const today = useMemo(() => schoolToday(), [])
  const [leads, setLeads] = useState<Lead[] | null>(null)
  const [instruments, setInstruments] = useState<InstrumentOption[]>([])
  const [teachers, setTeachers] = useState<TeacherOption[]>([])
  const [error, setError] = useState<string | null>(null)
  const [notice, setNotice] = useState<string | null>(null)
  const [onlyUpcoming, setOnlyUpcoming] = useState(true)
  const [dialog, setDialog] = useState<Dialog | null>(null)

  const load = useCallback(async () => {
    setError(null)
    try {
      const [list, instrumentList, teacherList] = await Promise.all([leadsGateway.list(), catalog.instruments(), isOwner ? catalog.teachers() : Promise.resolve([])])
      setLeads(list)
      setInstruments(instrumentList)
      setTeachers(teacherList)
    } catch (failure) {
      setError(failureText(failure, 'Não foi possível carregar os interessados.'))
    }
  }, [leadsGateway, catalog, isOwner])

  useEffect(() => {
    if (profile) void load()
  }, [profile, load])

  const visible = useMemo(() => (onlyUpcoming ? upcomingTrials(leads ?? [], today) : (leads ?? [])), [leads, onlyUpcoming, today])

  async function save(lead: Lead | null, body: SaveLead) {
    try {
      await leadsGateway.save(lead?.id ?? null, body)
    } catch (failure) {
      return failureText(failure, 'Não foi possível salvar o interessado.')
    }
    setDialog(null)
    await load()
    return null
  }

  async function remove(lead: Lead) {
    try {
      await leadsGateway.remove(lead.id)
    } catch (failure) {
      return failureText(failure, 'Não foi possível excluir o interessado.')
    }
    setDialog(null)
    await load()
    return null
  }

  async function setStatus(lead: Lead, status: Exclude<LeadStatus, 'enrolled'>) {
    try {
      await leadsGateway.setStatus(lead.id, status)
    } catch (failure) {
      return failureText(failure, 'Não foi possível registrar o resultado.')
    }
    setDialog(null)
    await load()
    return null
  }

  async function createStudent(lead: Lead, student: SaveStudent) {
    let studentId: number
    try {
      studentId = (await studentsGateway.create(student)).id
    } catch (failure) {
      return failureText(failure, 'Não foi possível cadastrar o aluno.')
    }
    try {
      await leadsGateway.markEnrolled(lead.id, studentId)
    } catch (failure) {
      setNotice(`Aluno cadastrado, mas o interessado não foi marcado como matriculado: ${failureText(failure, 'tente de novo.')}`)
      setDialog(null)
      await load()
      return null
    }
    if (can('enrollments_manage')) {
      setDialog({ kind: 'enroll', lead, studentId })
    } else {
      setNotice('Aluno cadastrado. A matrícula é feita pelo administrador.')
      setDialog(null)
    }
    await load()
    return null
  }

  async function enroll(enrollment: SaveEnrollment) {
    try {
      await enrollmentsGateway.create(enrollment)
    } catch (failure) {
      return failureText(failure, 'Não foi possível salvar a matrícula.')
    }
    setNotice('Matrícula criada.')
    setDialog(null)
    return null
  }

  function closeEnrollment() {
    setNotice('Aluno cadastrado. Falta fazer a matrícula em Matrículas.')
    setDialog(null)
  }

  return (
    <main className="flex flex-col gap-6 px-5 md:px-0">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <h1 className="m-0 font-display text-4xl font-medium tracking-tight md:text-5xl">{isOwner ? 'Interessados' : 'Minhas aulas experimentais'}</h1>
        {canManage && (
          <Button
            className="fixed right-5 bottom-24 z-10 h-13 gap-2 rounded-2xl px-5 md:static md:h-11 md:rounded-xl md:px-4"
            onClick={() => setDialog({ kind: 'form', lead: null })}
          >
            <Plus size={20} strokeWidth={1.8} aria-hidden="true" className="md:hidden" />
            Novo interessado
          </Button>
        )}
      </div>
      <div className="flex gap-2" role="group" aria-label="Filtro">
        {[true, false].map((upcoming) => (
          <Button
            key={String(upcoming)}
            variant="secondary"
            aria-pressed={onlyUpcoming === upcoming}
            className="rounded-full px-4 font-medium aria-pressed:bg-primary"
            onClick={() => setOnlyUpcoming(upcoming)}
          >
            {upcoming ? 'Próximas aulas' : 'Todos'}
          </Button>
        ))}
      </div>
      {notice && (
        <p role="status" className="m-0 rounded-xl border border-line shadow-card bg-surface p-3">
          {notice}
        </p>
      )}
      {error && (
        <div role="alert" className="flex flex-wrap items-center gap-3 text-danger">
          {error}
          <Button variant="secondary" onClick={() => void load()}>
            Tentar de novo
          </Button>
        </div>
      )}
      {!error && leads === null && <ListSkeleton />}
      {leads && leads.length === 0 && (
        <EmptyState
          icon={UserPlus}
          title="Nenhum interessado cadastrado"
          hint="Cadastre quem marcou uma aula experimental para acompanhar o resultado e matricular."
          action={canManage ? { label: 'Novo interessado', onClick: () => setDialog({ kind: 'form', lead: null }) } : undefined}
        />
      )}
      {leads && leads.length > 0 && visible.length === 0 && (
        <EmptyState
          icon={UserPlus}
          title="Nenhuma aula experimental marcada"
          hint="Veja todos os interessados para acompanhar quem já fez a aula."
          action={{ label: 'Ver todos', secondary: true, onClick: () => setOnlyUpcoming(false) }}
        />
      )}
      {visible.length > 0 && (
        <div className={listBox}>
          <ul className={listItems}>
            {visible.map((lead) => {
              const link = lead.status === 'scheduled' ? whatsAppUrl(lead) : null
              const convert = canConvert && lead.status === 'attended'
              return (
                <li
                  key={lead.id}
                  className={`grid grid-cols-[minmax(0,1fr)_auto] gap-x-3 gap-y-2 p-3.5 md:grid-cols-[110px_minmax(0,1fr)_auto_auto] md:items-center md:gap-4 md:px-6 md:py-3.5 ${listRow}`}
                >
                  <span className="hidden font-bold md:block">
                    {trialText(lead)}
                    <span className="block text-[13px] font-semibold text-muted-foreground">{lead.trialClassAt ? trialTime(lead.trialClassAt) : ''}</span>
                  </span>
                  <span className="min-w-0">
                    <span className="block text-base font-semibold">{lead.name}</span>
                    <span className="block text-[13px] text-muted-foreground">
                      <span className="md:hidden">
                        {trialText(lead)} {lead.trialClassAt ? `às ${trialTime(lead.trialClassAt)}` : ''}
                        {' · '}
                      </span>
                      {leadSummary(lead, isOwner) || 'Sem instrumento'}
                    </span>
                  </span>
                  <span className="col-start-2 row-start-1 justify-self-end md:col-start-3">
                    <Badge variant={LEAD_VARIANTS[lead.status]}>{LEAD_LABELS[lead.status]}</Badge>
                  </span>
                  <span className="col-span-2 flex flex-wrap gap-2 md:col-span-1 md:col-start-4 md:justify-end">
                    {link && (
                      <Button variant="secondary" asChild>
                        <a href={link} target="_blank" rel="noreferrer">
                          WhatsApp
                        </a>
                      </Button>
                    )}
                    {convert && <Button aria-label={`Converter ${lead.name} em aluno`} onClick={() => setDialog({ kind: 'student', lead })}>Converter em aluno</Button>}
                    {!convert && canManage && (isOwner || lead.status !== 'enrolled') && (
                      <Button variant="secondary" aria-label={`Editar ${lead.name}`} onClick={() => setDialog({ kind: 'form', lead })}>
                        Editar
                      </Button>
                    )}
                    {!isOwner && canResult && lead.status !== 'enrolled' && (
                      <Button variant="secondary" onClick={() => setDialog({ kind: 'result', lead })}>
                        Registrar resultado
                      </Button>
                    )}
                  </span>
                </li>
              )
            })}
          </ul>
        </div>
      )}
      {dialog?.kind === 'form' && (
        <LeadFormModal lead={dialog.lead} instruments={instruments} teachers={isOwner ? teachers.filter((teacher) => teacher.active) : null} canSetResult={canResult} onSubmit={(body) => save(dialog.lead, body)} onDelete={isOwner ? remove : undefined} onClose={() => setDialog(null)} />
      )}
      {dialog?.kind === 'result' && <LeadResultModal lead={dialog.lead} onSubmit={(status) => setStatus(dialog.lead, status)} onClose={() => setDialog(null)} />}
      {dialog?.kind === 'student' && (
        <StudentFormModal
          student={null}
          initial={{ name: dialog.lead.name, phone: dialog.lead.phone }}
          onSubmit={(student) => createStudent(dialog.lead, student)}
          onClose={() => setDialog(null)}
        />
      )}
      {dialog?.kind === 'enroll' && (
        <EnrollmentFormModal
          prefill={{ studentId: dialog.studentId, instrumentId: dialog.lead.instrumentId, teacherId: dialog.lead.teacherId }}
          onSubmit={enroll}
          onClose={closeEnrollment}
        />
      )}
    </main>
  )
}
