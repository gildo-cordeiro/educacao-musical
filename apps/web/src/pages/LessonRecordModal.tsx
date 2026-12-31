import { stackedField } from '@/lib/utils'
import { useState, type FormEvent } from 'react'
import { Modal } from '../components/Modal'
import { Button } from '../components/ui/button'
import { Input } from '../components/ui/input'
import { Label } from '../components/ui/label'
import { Textarea } from '../components/ui/textarea'
import {
  ATTENDANCE_LABELS,
  blockedReason,
  dayMonth,
  longDate,
  timeRange,
  timeText,
  unmarkedWarning,
  type AttendanceRow,
  type AttendanceStatus,
  type Holiday,
  type Lesson,
} from '../lib/lessons'
import type { AttendanceMark } from './lessonsGateway'

interface LessonRecordModalProps {
  lesson: Lesson
  holiday: Holiday | undefined
  today: string
  isOwner: boolean
  canCancel?: boolean
  canMakeup?: boolean
  onSave: (report: string | null, attendance: AttendanceMark[]) => Promise<string | null>
  onCancelLesson: (cancelled: boolean) => Promise<string | null>
  onMakeup: (row: AttendanceRow) => void
  onUnmakeup: (row: AttendanceRow) => Promise<string | null>
  onClose: () => void
}

const STATUSES: AttendanceStatus[] = ['present', 'absent', 'absent_makeup']

interface Entry {
  status: AttendanceStatus | null
  note: string
}

export function LessonRecordModal({ lesson, holiday, today, isOwner, canCancel = isOwner, canMakeup = true, onSave, onCancelLesson, onMakeup, onUnmakeup, onClose }: LessonRecordModalProps) {
  const [entries, setEntries] = useState<Record<number, Entry>>(() =>
    Object.fromEntries(lesson.attendance.map((row) => [row.studentId, { status: row.status, note: row.note ?? '' }])),
  )
  const [report, setReport] = useState(lesson.report ?? '')
  const [error, setError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)

  const blocked = blockedReason(lesson, holiday, today)
  const rows = lesson.attendance.map((row) => ({ row, entry: entries[row.studentId] ?? { status: null, note: '' } }))
  const warning = blocked ? null : unmarkedWarning(rows.map((item) => item.entry))

  function change(studentId: number, entry: Partial<Entry>) {
    setEntries((current) => ({ ...current, [studentId]: { status: null, note: '', ...current[studentId], ...entry } }))
  }

  async function run(action: () => Promise<string | null>) {
    setSaving(true)
    setError(null)
    const failure = await action()
    setSaving(false)
    if (failure) setError(failure)
  }

  function submit(event: FormEvent) {
    event.preventDefault()
    void run(() =>
      onSave(
        report.trim() === '' ? null : report.trim(),
        rows.map(({ row, entry }) => ({
          studentId: row.studentId,
          status: entry.status,
          note: entry.status && entry.note.trim() !== '' ? entry.note.trim() : null,
        })),
      ),
    )
  }

  const subtitle = `${longDate(lesson.date)} · ${timeRange(lesson)} · ${lesson.roomName}`

  return (
    <Modal title="Registro da aula" subtitle={subtitle} onClose={onClose}>
      <form onSubmit={submit} className="flex flex-col gap-4">
        {lesson.makeupForDate && (
          <p className="m-0 text-[13px] text-muted-foreground">Reposição da aula de {dayMonth(lesson.makeupForDate)}.</p>
        )}
        {blocked && (
          <p role="status" className="m-0 rounded-xl border border-line shadow-card bg-surface p-3">
            {blocked}
          </p>
        )}
        <fieldset className="m-0 flex flex-col gap-3 border-0 p-0" disabled={blocked !== null}>
          <legend className="mb-1 p-0 text-sm font-semibold">Presença</legend>
          {rows.length === 0 && <p className="m-0 text-muted-foreground">Nenhum aluno nesta aula.</p>}
          {rows.map(({ row, entry }) => (
            <div key={row.studentId} className="flex flex-col gap-2 rounded-xl border border-line-strong p-3">
              <span className="font-semibold">{row.studentName}</span>
              <div className="flex flex-wrap gap-2" role="group" aria-label={`Presença de ${row.studentName}`}>
                {STATUSES.map((status) => (
                  <Button
                    key={status}
                    type="button"
                    variant="secondary"
                    aria-pressed={entry.status === status}
                    className="rounded-full px-4 font-medium aria-pressed:bg-primary"
                    onClick={() => change(row.studentId, { status: entry.status === status ? null : status })}
                  >
                    {ATTENDANCE_LABELS[status]}
                  </Button>
                ))}
              </div>
              {entry.status && (
                <Input
                  aria-label={`Observação de ${row.studentName}`}
                  placeholder="Observação"
                  value={entry.note}
                  onChange={(event) => change(row.studentId, { note: event.target.value })}
                />
              )}
              {row.status === 'absent_makeup' && canMakeup && (
                <MakeupLine row={row} saved={entry.status === 'absent_makeup'} onSchedule={() => onMakeup(row)} onUnschedule={() => void run(() => onUnmakeup(row))} />
              )}
            </div>
          ))}
        </fieldset>
        {warning && <p className="m-0 text-[13px] text-muted-foreground">{warning}</p>}
        <Label className={stackedField}>
          Relatório da aula
          <Textarea value={report} disabled={lesson.status === 'cancelled'} onChange={(event) => setReport(event.target.value)} placeholder="O que foi trabalhado hoje…" />
        </Label>
        {error && (
          <p role="alert" className="text-danger">
            {error}
          </p>
        )}
        <div className="flex flex-wrap justify-between gap-3">
          {canCancel ? (
            <Button type="button" variant="secondary" disabled={saving} onClick={() => void run(() => onCancelLesson(lesson.status !== 'cancelled'))}>
              {lesson.status === 'cancelled' ? 'Reativar aula' : 'Cancelar aula'}
            </Button>
          ) : (
            <span />
          )}
          <div className="flex gap-3">
            <Button type="button" variant="ghost" onClick={onClose}>
              Fechar
            </Button>
            <Button type="submit" disabled={saving || lesson.status === 'cancelled'}>
              Salvar
            </Button>
          </div>
        </div>
      </form>
    </Modal>
  )
}

interface MakeupLineProps {
  row: AttendanceRow
  saved: boolean
  onSchedule: () => void
  onUnschedule: () => void
}

function MakeupLine({ row, saved, onSchedule, onUnschedule }: MakeupLineProps) {
  if (!saved) return <p className="m-0 text-[13px] text-muted-foreground">Salve a presença para agendar a reposição.</p>
  if (!row.makeup) {
    return (
      <Button type="button" className="self-start" onClick={onSchedule}>
        Agendar reposição
      </Button>
    )
  }
  return (
    <div className="flex flex-wrap items-center gap-2">
      <span className="text-sm font-semibold">
        Reposição em {dayMonth(row.makeup.date)} às {timeText(row.makeup.startTime)}
      </span>
      <Button type="button" variant="secondary" onClick={onSchedule}>
        Remarcar
      </Button>
      <Button type="button" variant="ghost" onClick={onUnschedule}>
        Desmarcar
      </Button>
    </div>
  )
}
