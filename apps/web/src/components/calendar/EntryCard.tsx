import { CalendarClock, DoorOpen, Music, Pencil, Repeat, Undo2, User, Users } from 'lucide-react'
import { useState } from 'react'
import { entryEnd, hasEnded, lessonTitle, slotRule, spotsText, type CalendarEntry } from '../../lib/calendar'
import { dayMonth, lessonSituation, longDate, pendingMakeups, timeRange, type AttendanceRow, type Lesson } from '../../lib/lessons'
import type { Lead } from '../../lib/leads'
import type { Slot } from '../../pages/slotsGateway'
import { Badge } from '../ui/badge'
import { Button } from '../ui/button'

export interface EntryCardActions {
  onRegister: (lesson: Lesson) => void
  onMakeup: (lesson: Lesson, row: AttendanceRow) => void
  onCancelLesson: (lesson: Lesson, cancelled: boolean) => Promise<string | null>
  onMove: (lesson: Lesson) => void
  onUndoMove: (lesson: Lesson) => Promise<string | null>
  onEditSlot: (slot: Slot) => void
  onEnroll: (slot: Slot) => void
  onTrialResult?: (lead: Lead) => void
  onOpenLeads?: () => void
}

interface EntryCardProps extends EntryCardActions {
  entry: CalendarEntry
  today: string
  isOwner: boolean
  canRecord?: boolean
  canMakeup?: boolean
  canMove?: boolean
  canMoveOthers?: boolean
  canCancel?: boolean
  ownTeacherId?: number | null
  canEditSlot?: (slot: Slot) => boolean
  canTrialResult?: boolean
}

function Row({ icon, children }: { icon: React.ReactNode; children: React.ReactNode }) {
  return (
    <p className="m-0 flex items-start gap-2.5 text-sm">
      <span className="mt-0.5 text-muted-foreground" aria-hidden="true">
        {icon}
      </span>
      <span>{children}</span>
    </p>
  )
}

function kindText(slot: Slot | null, lesson: Lesson): string {
  if (slot?.kind === 'group' || lesson.attendance.length > 1) return 'Grupo'
  return 'Individual'
}

export function EntryCard(props: EntryCardProps) {
  if (props.entry.type === 'trial') return <TrialCard entry={props.entry} canResult={props.canTrialResult ?? false} onResult={props.onTrialResult} onOpenLeads={props.onOpenLeads} />
  return props.entry.type === 'lesson' ? <LessonCard {...props} entry={props.entry} /> : <FreeCard {...props} entry={props.entry} />
}

function LessonCard({ entry, today, isOwner, canRecord = true, canMakeup = true, canMove = true, canMoveOthers = true, canCancel = isOwner, ownTeacherId = null, canEditSlot = () => isOwner, onRegister, onMakeup, onCancelLesson, onMove, onUndoMove, onEditSlot, onEnroll }: EntryCardProps & { entry: Extract<CalendarEntry, { type: 'lesson' }> }) {
  const { lesson, slot } = entry
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)
  const situation = lessonSituation(lesson, today)
  const pending = pendingMakeups(lesson)[0]
  const cancelled = lesson.status === 'cancelled'
  const mine = ownTeacherId === null || lesson.teacherId === ownTeacherId
  const movable = (mine ? canMove : canMoveOthers) && !cancelled && !lesson.makeupForDate && !lesson.report && !lesson.attendance.some((row) => row.status !== null) && !hasEnded(entry)

  async function toggleCancelled() {
    setBusy(true)
    setError(null)
    const failure = await onCancelLesson(lesson, !cancelled)
    setBusy(false)
    if (failure) setError(failure)
  }

  async function undo() {
    setBusy(true)
    setError(null)
    const failure = await onUndoMove(lesson)
    setBusy(false)
    if (failure) setError(failure)
  }

  return (
    <div className="flex flex-col gap-3">
      <div>
        <h3 className="m-0 font-display text-xl font-medium">{lessonTitle(lesson)}</h3>
        <p className="m-0 mt-0.5 text-[13px] text-muted-foreground">
          {longDate(lesson.date)} · {timeRange(lesson)}
        </p>
      </div>
      <div className="flex flex-col gap-1.5">
        <Row icon={<User size={16} />}>{lesson.teacherName}</Row>
        <Row icon={<DoorOpen size={16} />}>
          {lesson.roomName} · {kindText(slot, lesson)}
          {slot?.kind === 'group' && ` · ${spotsText(slot)}`}
        </Row>
        <Row icon={<Users size={16} />}>
          <Badge variant={situation.variant}>{situation.label}</Badge>
        </Row>
      </div>
      <div className="flex flex-wrap gap-2">
        {lesson.movedToDate ? null : pending ? (
          canMakeup && mine && (
            <Button size="sm" onClick={() => onMakeup(lesson, pending)}>
              Agendar reposição
            </Button>
          )
        ) : (
          canRecord && mine && (
            <Button size="sm" variant={situation.label === 'A registrar' ? 'default' : 'secondary'} onClick={() => onRegister(lesson)}>
              Registrar aula
            </Button>
          )
        )}
        {isOwner && slot?.kind === 'group' && slot.active && slot.students.length < slot.capacity && (
          <Button size="sm" variant="secondary" onClick={() => onEnroll(slot)}>
            Matricular aluno aqui
          </Button>
        )}
        {movable && (
          <Button size="sm" variant="secondary" onClick={() => onMove(lesson)}>
            <CalendarClock aria-hidden="true" />
            Mover só esta aula
          </Button>
        )}
        {canCancel && mine && !lesson.movedToDate && (
          <Button size="sm" variant="secondary" disabled={busy} onClick={() => void toggleCancelled()}>
            {cancelled ? 'Reativar aula' : 'Cancelar só esta aula'}
          </Button>
        )}
      </div>
      {error && (
        <p role="alert" className="m-0 text-[13px] text-danger">
          {error}
        </p>
      )}
      <div className="rounded-xl border border-line bg-background p-3 text-[13px]">
        {lesson.movedToDate ? (
          <>
            <p className="m-0 flex items-center gap-1.5 font-semibold">
              <CalendarClock size={15} aria-hidden="true" />
              Aula movida
            </p>
            <p className="m-0 mt-1 text-muted-foreground">Esta aula foi para {longDate(lesson.movedToDate)}. O horário fixo não muda.</p>
            <Button size="sm" variant="secondary" className="mt-2" disabled={busy} onClick={() => void undo()}>
              <Undo2 aria-hidden="true" />
              Desfazer e manter neste dia
            </Button>
          </>
        ) : lesson.movedFromDate ? (
          <>
            <p className="m-0 flex items-center gap-1.5 font-semibold">
              <CalendarClock size={15} aria-hidden="true" />
              Aula movida, só neste dia
            </p>
            <p className="m-0 mt-1 text-muted-foreground">Era {longDate(lesson.movedFromDate)}. O horário fixo não muda.</p>
            <Button size="sm" variant="secondary" className="mt-2" disabled={busy} onClick={() => void undo()}>
              <Undo2 aria-hidden="true" />
              Voltar para o dia original
            </Button>
          </>
        ) : lesson.makeupForDate ? (
          <>
            <p className="m-0 flex items-center gap-1.5 font-semibold">Aula avulsa, só neste dia</p>
            <p className="m-0 mt-1 text-muted-foreground">Reposição da aula de {dayMonth(lesson.makeupForDate)}. O horário fixo não muda.</p>
          </>
        ) : (
          <>
            <p className="m-0 flex items-center gap-1.5 font-semibold">
              <Repeat size={15} aria-hidden="true" />
              Faz parte do horário fixo
            </p>
            <p className="m-0 mt-1 text-muted-foreground">
              {slot
                ? `${slotRule(slot)}. Mudar aqui vale para todas as semanas daqui para frente.`
                : 'Esta aula veio de um horário fixo que já mudou. Veja o horário no calendário.'}
            </p>
            {slot && canEditSlot(slot) && (
              <Button size="sm" variant="secondary" className="mt-2" onClick={() => onEditSlot(slot)}>
                <Pencil aria-hidden="true" />
                Editar horário fixo
              </Button>
            )}
          </>
        )}
      </div>
    </div>
  )
}

function FreeCard({ entry, isOwner, canEditSlot = () => isOwner, onEditSlot, onEnroll }: EntryCardProps & { entry: Extract<CalendarEntry, { type: 'free' }> }) {
  const { slot } = entry
  return (
    <div className="flex flex-col gap-3">
      <div>
        <h3 className="m-0 font-display text-xl font-medium">{slot.active ? 'Horário livre' : 'Horário desativado'}</h3>
        <p className="m-0 mt-0.5 text-[13px] text-muted-foreground">{slotRule(slot)}</p>
      </div>
      <div className="flex flex-col gap-1.5">
        <Row icon={<User size={16} />}>{slot.teacherName}</Row>
        <Row icon={<DoorOpen size={16} />}>
          {slot.roomName} · {slot.kind === 'group' ? 'Grupo' : 'Individual'}
        </Row>
        <Row icon={<Users size={16} />}>
          <Badge variant={slot.active ? 'success' : 'neutral'}>{slot.active ? spotsText(slot) : 'Desativado'}</Badge>
        </Row>
      </div>
      <p className="m-0 text-[13px] text-muted-foreground">
        {slot.active
          ? 'Sem aluno, o horário não vira aula: aparece tracejado até alguém ser matriculado.'
          : 'Horário desativado não gera aulas. Ligue o horário ativo para voltar a usá-lo.'}
      </p>
      {(isOwner || canEditSlot(slot)) && (
        <div className="flex flex-wrap gap-2">
          {isOwner && slot.active && (
            <Button size="sm" onClick={() => onEnroll(slot)}>
              Matricular aluno aqui
            </Button>
          )}
          {canEditSlot(slot) && (
            <Button size="sm" variant="secondary" onClick={() => onEditSlot(slot)}>
              <Pencil aria-hidden="true" />
              Editar horário
            </Button>
          )}
        </div>
      )}
    </div>
  )
}

function TrialCard({ entry, canResult, onResult, onOpenLeads }: { entry: Extract<CalendarEntry, { type: 'trial' }>; canResult: boolean; onResult?: (lead: Lead) => void; onOpenLeads?: () => void }) {
  const { lead } = entry
  return (
    <div className="flex flex-col gap-3">
      <div>
        <h3 className="m-0 font-display text-xl font-medium">{lead.name}</h3>
        <p className="m-0 mt-0.5 text-[13px] text-muted-foreground">
          {longDate(entry.date)} · {entry.startTime} às {entryEnd(entry)}
        </p>
      </div>
      <div className="flex flex-col gap-1.5">
        <Row icon={<Music size={16} />}>{lead.instrumentName ?? 'Instrumento a definir'}</Row>
        <Row icon={<User size={16} />}>{lead.teacherName ?? 'Professor a definir'}</Row>
        <Row icon={<Users size={16} />}>
          <Badge variant="warning">Aula experimental agendada</Badge>
        </Row>
      </div>
      <div className="flex flex-wrap gap-2">
        {canResult && onResult && (
          <Button size="sm" onClick={() => onResult(lead)}>
            Registrar resultado
          </Button>
        )}
        {onOpenLeads && (
          <Button size="sm" variant="secondary" onClick={onOpenLeads}>
            Abrir em Interessados
          </Button>
        )}
      </div>
      <p className="m-0 text-[13px] text-muted-foreground">Não é aula do horário fixo: depois do resultado, matricule o aluno para ele entrar na agenda toda semana.</p>
    </div>
  )
}
