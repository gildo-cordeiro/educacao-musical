export type AttendanceStatus = 'present' | 'absent' | 'absent_makeup'

export const ATTENDANCE_LABELS: Record<AttendanceStatus, string> = {
  present: 'Presente',
  absent: 'Faltou',
  absent_makeup: 'Faltou, com reposição',
}

export interface MakeupInfo {
  lessonId: number
  date: string
  startTime: string
  roomId: number
}

export interface AttendanceRow {
  studentId: number
  studentName: string
  status: AttendanceStatus | null
  note: string | null
  makeup: MakeupInfo | null
}

export interface Lesson {
  id: number
  date: string
  startTime: string
  durationMin: number
  status: 'scheduled' | 'held' | 'cancelled' | 'makeup'
  report: string | null
  roomId: number
  roomName: string
  teacherId: number
  teacherName: string
  makeupForDate: string | null
  movedFromDate: string | null
  movedToDate: string | null
  attendance: AttendanceRow[]
}

export interface Holiday {
  date: string
  name: string | null
}

export type SituationVariant = 'success' | 'danger' | 'warning' | 'neutral'

function pad(value: number): string {
  return String(value).padStart(2, '0')
}

function parse(iso: string): Date {
  const [year = 0, month = 1, day = 1] = iso.split('-').map(Number)
  return new Date(year, month - 1, day)
}

function format(date: Date): string {
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`
}

export function addDays(iso: string, days: number): string {
  const date = parse(iso)
  date.setDate(date.getDate() + days)
  return format(date)
}

export function weekStart(iso: string): string {
  const weekday = parse(iso).getDay()
  return addDays(iso, weekday === 0 ? -6 : 1 - weekday)
}

export function weekDays(iso: string): string[] {
  const start = weekStart(iso)
  return Array.from({ length: 7 }, (_, index) => addDays(start, index))
}

export function longDate(iso: string): string {
  const text = new Intl.DateTimeFormat('pt-BR', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' }).format(parse(iso))
  return text.charAt(0).toUpperCase() + text.slice(1).replace(',', '')
}

export function shortDay(iso: string): string {
  const text = new Intl.DateTimeFormat('pt-BR', { weekday: 'short', day: '2-digit' }).format(parse(iso)).replace('.', '')
  return text.charAt(0).toUpperCase() + text.slice(1)
}

export function dayMonth(iso: string): string {
  return `${iso.slice(8, 10)}/${iso.slice(5, 7)}`
}

export function weekTitle(iso: string): string {
  const days = weekDays(iso)
  return `${dayMonth(days[0] ?? iso)} a ${dayMonth(days[6] ?? iso)}`
}

export function dayLabel(iso: string, today: string): string {
  if (iso === today) return 'Hoje'
  if (iso === addDays(today, 1)) return 'Amanhã'
  if (iso === addDays(today, -1)) return 'Ontem'
  return ''
}

export function timeText(time: string): string {
  return time.slice(0, 5)
}

export function endTime(startTime: string, durationMin: number): string {
  const [hours = 0, minutes = 0] = startTime.split(':').map(Number)
  const total = hours * 60 + minutes + durationMin
  return `${pad(Math.floor(total / 60) % 24)}:${pad(total % 60)}`
}

export function timeRange(lesson: Pick<Lesson, 'startTime' | 'durationMin'>): string {
  return `${timeText(lesson.startTime)} a ${endTime(lesson.startTime, lesson.durationMin)}`
}

export function studentsLabel(lesson: Lesson): string {
  const names = lesson.attendance.map((row) => row.studentName)
  if (names.length === 0) return 'Sem alunos'
  return names.length > 3 ? `${names.length} alunos` : names.join(', ')
}

export function lessonSituation(lesson: Lesson, today: string): { label: string; variant: SituationVariant } {
  if (lesson.status === 'cancelled') return { label: 'Cancelada', variant: 'neutral' }
  const rows = lesson.attendance
  const marked = rows.filter((row) => row.status !== null)
  if (marked.length < rows.length || rows.length === 0) {
    return lesson.date > today ? { label: 'Agendada', variant: 'neutral' } : { label: 'A registrar', variant: 'warning' }
  }
  const absent = marked.filter((row) => row.status !== 'present').length
  if (absent === 0) return { label: 'Presente', variant: 'success' }
  if (absent === rows.length) return { label: 'Faltou', variant: 'danger' }
  return { label: 'Presença parcial', variant: 'warning' }
}

export function pendingMakeups(lesson: Lesson): AttendanceRow[] {
  return lesson.attendance.filter((row) => row.status === 'absent_makeup' && row.makeup === null)
}

export function blockedReason(lesson: Lesson, holiday: Holiday | undefined, today: string): string | null {
  if (lesson.status === 'cancelled') return 'Aula cancelada: não há presença para marcar.'
  if (holiday) return 'Feriado: não há presença para marcar.'
  if (lesson.date > today) return 'A presença pode ser marcada a partir do dia da aula.'
  return null
}

export function unmarkedWarning(rows: { status: AttendanceStatus | null }[]): string | null {
  const count = rows.filter((row) => row.status === null).length
  if (count === 0) return null
  return count === 1 ? 'Falta marcar a presença de 1 aluno.' : `Falta marcar a presença de ${count} alunos.`
}
