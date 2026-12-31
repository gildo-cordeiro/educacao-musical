import { addDays, endTime, studentsLabel, timeText, weekDays, type Holiday, type Lesson } from './lessons'
import type { Slot } from '../pages/slotsGateway'
import { trialDate, trialTime, type Lead } from './leads'

export type CalendarView = 'day' | 'week' | 'month' | 'list'

export const MAX_PERIOD_DAYS = 31

const WEEKDAY_NAMES = ['domingo', 'segunda-feira', 'terça-feira', 'quarta-feira', 'quinta-feira', 'sexta-feira', 'sábado']
const WEEKDAY_SHORT = ['dom', 'seg', 'ter', 'qua', 'qui', 'sex', 'sáb']

interface BaseEntry {
  key: string
  date: string
  startTime: string
  durationMin: number
}

export interface LessonEntry extends BaseEntry {
  type: 'lesson'
  lesson: Lesson
  slot: Slot | null
}

export interface FreeEntry extends BaseEntry {
  type: 'free'
  slot: Slot
}

export interface TrialEntry extends BaseEntry {
  type: 'trial'
  lead: Lead
}

export type CalendarEntry = LessonEntry | FreeEntry | TrialEntry

export interface PlacedEntry {
  entry: CalendarEntry
  column: number
  columns: number
}

export interface Filters {
  showFree: boolean
  showInactive: boolean
  hiddenTeachers: ReadonlySet<number>
}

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

export function weekdayOf(iso: string): number {
  return parse(iso).getDay()
}

export function weekdayName(weekday: number): string {
  return WEEKDAY_NAMES[weekday] ?? ''
}

export function weekdayShort(iso: string): string {
  return WEEKDAY_SHORT[weekdayOf(iso)] ?? ''
}

export function dayNumber(iso: string): number {
  return parse(iso).getDate()
}

export function addMonths(iso: string, months: number): string {
  const date = parse(iso)
  const day = date.getDate()
  date.setDate(1)
  date.setMonth(date.getMonth() + months)
  const lastDay = new Date(date.getFullYear(), date.getMonth() + 1, 0).getDate()
  date.setDate(Math.min(day, lastDay))
  return format(date)
}

export function sameMonth(a: string, b: string): boolean {
  return a.slice(0, 7) === b.slice(0, 7)
}

export function monthDays(iso: string): string[] {
  const first = `${iso.slice(0, 7)}-01`
  const lead = (weekdayOf(first) + 6) % 7
  const start = addDays(first, -lead)
  const last = addDays(addMonths(first, 1), -1)
  const total = Math.ceil((lead + dayNumber(last)) / 7) * 7
  return Array.from({ length: total }, (_, index) => addDays(start, index))
}

export function viewRange(view: CalendarView, iso: string): { from: string; to: string } {
  if (view === 'week') {
    const days = weekDays(iso)
    return { from: days[0] ?? iso, to: days[6] ?? iso }
  }
  if (view === 'month') {
    const days = monthDays(iso)
    return { from: days[0] ?? iso, to: days[days.length - 1] ?? iso }
  }
  return { from: iso, to: iso }
}

export function splitPeriod(from: string, to: string, maxDays = MAX_PERIOD_DAYS): { from: string; to: string }[] {
  const parts: { from: string; to: string }[] = []
  let start = from
  while (start <= to) {
    const end = addDays(start, maxDays - 1)
    parts.push({ from: start, to: end < to ? end : to })
    start = addDays(start, maxDays)
  }
  return parts
}

export function shiftView(view: CalendarView, iso: string, direction: number): string {
  if (view === 'week') return addDays(iso, 7 * direction)
  if (view === 'month') return addMonths(iso, direction)
  return addDays(iso, direction)
}

function capitalize(text: string): string {
  return text.charAt(0).toUpperCase() + text.slice(1)
}

export function viewTitle(view: CalendarView, iso: string): string {
  const date = parse(iso)
  if (view === 'month') return capitalize(new Intl.DateTimeFormat('pt-BR', { month: 'long', year: 'numeric' }).format(date))
  if (view === 'week') {
    const days = weekDays(iso)
    const first = parse(days[0] ?? iso)
    const last = parse(days[6] ?? iso)
    const short = (value: Date) => new Intl.DateTimeFormat('pt-BR', { day: 'numeric', month: 'short' }).format(value).replace(/\./g, '').replace(' de ', ' ')
    return `${short(first)} – ${short(last)} ${last.getFullYear()}`
  }
  const text = new Intl.DateTimeFormat('pt-BR', { weekday: 'short', day: 'numeric', month: 'short', year: 'numeric' }).format(date)
  return capitalize(text.replace(/\./g, '').replace(',', '').replace(/ de /g, ' '))
}

export function minutesOf(time: string): number {
  const [hours = 0, minutes = 0] = time.split(':').map(Number)
  return hours * 60 + minutes
}

export function timeFromMinutes(total: number): string {
  return `${pad(Math.floor(total / 60) % 24)}:${pad(total % 60)}`
}

export function findSlot(lesson: Lesson, slots: Slot[]): Slot | null {
  if (lesson.makeupForDate) return null
  const weekday = weekdayOf(lesson.date)
  const start = timeText(lesson.startTime)
  return slots.find((slot) => slot.weekday === weekday && slot.teacherId === lesson.teacherId && timeText(slot.startTime) === start) ?? null
}

export function lessonTitle(lesson: Lesson): string {
  const names = lesson.attendance.map((row) => row.studentName)
  if (lesson.makeupForDate) return `Reposição · ${names[0] ?? 'aluno'}`
  return studentsLabel(lesson)
}

export function shortStudents(lesson: Lesson, slot: Slot | null): string {
  const names = lesson.attendance.map((row) => row.studentName)
  if (lesson.makeupForDate) return `Rep. ${firstAndInitial(names[0] ?? '')}`
  if (slot?.kind === 'group' || names.length > 1) return `Grupo (${names.length})`
  return firstAndInitial(names[0] ?? 'Sem alunos')
}

export function trialLabel(lead: Pick<Lead, 'name'>): string {
  return firstAndInitial(lead.name)
}

function firstAndInitial(name: string): string {
  const parts = name.trim().split(/\s+/)
  const first = parts[0] ?? ''
  const last = parts.length > 1 ? parts[parts.length - 1] : ''
  return last ? `${first} ${last.charAt(0)}.` : first
}

export function buildEntries(
  date: string,
  lessons: Lesson[],
  slots: Slot[],
  holidays: ReadonlyMap<string, Holiday>,
  today: string,
  filters: Filters,
  trials: Lead[] = [],
): CalendarEntry[] {
  const visible = (teacherId: number) => !filters.hiddenTeachers.has(teacherId)
  const entries: CalendarEntry[] = lessons
    .filter((lesson) => lesson.date === date && visible(lesson.teacherId))
    .map((lesson) => ({
      type: 'lesson',
      key: `lesson-${lesson.id}`,
      date,
      startTime: timeText(lesson.startTime),
      durationMin: lesson.durationMin,
      lesson,
      slot: findSlot(lesson, slots),
    }))
  for (const lead of trials) {
    if (lead.status !== 'scheduled' || !lead.trialClassAt || trialDate(lead.trialClassAt) !== date || !visible(lead.teacherId ?? -1)) continue
    entries.push({ type: 'trial', key: `trial-${lead.id}`, date, startTime: trialTime(lead.trialClassAt), durationMin: 60, lead })
  }
  if (!filters.showFree && !filters.showInactive) return entries
  if (holidays.has(date) || date < today) return entries
  const weekday = weekdayOf(date)
  for (const slot of slots) {
    if (slot.weekday !== weekday || !visible(slot.teacherId) || slot.students.length > 0) continue
    if (slot.active ? !filters.showFree : !filters.showInactive) continue
    entries.push({ type: 'free', key: `slot-${slot.id}-${date}`, date, startTime: timeText(slot.startTime), durationMin: slot.durationMin, slot })
  }
  return entries
}

export function placeEntries(entries: CalendarEntry[]): PlacedEntry[] {
  const sorted = [...entries].sort((a, b) => minutesOf(a.startTime) - minutesOf(b.startTime) || b.durationMin - a.durationMin)
  const placed: PlacedEntry[] = []
  let cluster: PlacedEntry[] = []
  let clusterEnd = 0
  let columnEnds: number[] = []

  const close = () => {
    for (const item of cluster) item.columns = columnEnds.length
    placed.push(...cluster)
    cluster = []
    columnEnds = []
  }

  for (const entry of sorted) {
    const start = minutesOf(entry.startTime)
    const end = start + entry.durationMin
    if (cluster.length > 0 && start >= clusterEnd) close()
    let column = columnEnds.findIndex((columnEnd) => columnEnd <= start)
    if (column === -1) {
      column = columnEnds.length
      columnEnds.push(end)
    } else {
      columnEnds[column] = end
    }
    cluster.push({ entry, column, columns: 1 })
    clusterEnd = cluster.length === 1 ? end : Math.max(clusterEnd, end)
  }
  close()
  return placed
}

export function hourBounds(entries: CalendarEntry[], minFrom = 8, minTo = 21): { from: number; to: number } {
  let from = minFrom
  let to = minTo
  for (const entry of entries) {
    const start = minutesOf(entry.startTime)
    from = Math.min(from, Math.floor(start / 60))
    to = Math.max(to, Math.ceil((start + entry.durationMin) / 60))
  }
  return { from, to: Math.min(to, 24) }
}

export function entryEnd(entry: CalendarEntry): string {
  return endTime(entry.startTime, entry.durationMin)
}

export function slotRule(slot: Pick<Slot, 'weekday' | 'startTime' | 'durationMin'>): string {
  const name = weekdayName(slot.weekday)
  const start = timeText(slot.startTime)
  return `Toda ${name} · ${start} às ${endTime(start, slot.durationMin)}`
}

export function spotsText(slot: Slot): string {
  const taken = slot.students.length
  if (slot.kind === 'individual') return taken === 0 ? 'Livre' : 'Ocupado'
  const free = slot.capacity - taken
  return `${taken} de ${slot.capacity} vagas${free === 0 ? ' · cheio' : ''}`
}

export function slotFromPointer(offsetY: number, hourHeight: number, firstHour: number): string {
  const minutes = Math.floor((offsetY / hourHeight) * 2) * 30 + firstHour * 60
  return timeFromMinutes(Math.min(Math.max(minutes, 0), 23 * 60 + 30))
}

export function dayHasClasses(date: string, slots: Slot[]): boolean {
  const weekday = weekdayOf(date)
  return slots.some((slot) => slot.active && slot.weekday === weekday && slot.students.length > 0)
}

export function hasEnded(entry: CalendarEntry, now: Date = new Date()): boolean {
  const [year = 0, month = 1, day = 1] = entry.date.split('-').map(Number)
  const end = new Date(year, month - 1, day, 0, minutesOf(entry.startTime) + entry.durationMin)
  return end <= now
}
