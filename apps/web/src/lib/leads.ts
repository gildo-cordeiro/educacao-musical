export type LeadStatus = 'scheduled' | 'attended' | 'enrolled' | 'dropped'

export const LEAD_LABELS: Record<LeadStatus, string> = {
  scheduled: 'Agendada',
  attended: 'Compareceu',
  enrolled: 'Matriculado',
  dropped: 'Desistiu',
}

export const LEAD_VARIANTS: Record<LeadStatus, 'warning' | 'success' | 'neutral'> = {
  scheduled: 'warning',
  attended: 'success',
  enrolled: 'success',
  dropped: 'neutral',
}

export interface Lead {
  id: number
  name: string
  phone: string | null
  instrumentId: number | null
  instrumentName: string | null
  teacherId: number | null
  teacherName: string | null
  trialClassAt: string | null
  status: LeadStatus
  studentId: number | null
}

const SCHOOL_ZONE = 'America/Sao_Paulo'
const SCHOOL_OFFSET = '-03:00'

function parts(iso: string): Record<string, string> {
  const formatted = new Intl.DateTimeFormat('en-CA', {
    timeZone: SCHOOL_ZONE,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    hourCycle: 'h23',
  }).formatToParts(new Date(iso))
  return Object.fromEntries(formatted.map((part) => [part.type, part.value]))
}

export function schoolToday(now: Date = new Date()): string {
  return trialDate(now.toISOString())
}

export function trialDate(iso: string): string {
  const { year, month, day } = parts(iso)
  return `${year}-${month}-${day}`
}

export function trialTime(iso: string): string {
  const { hour, minute } = parts(iso)
  return `${hour}:${minute}`
}

export function toTrialIso(date: string, time: string): string {
  return `${date}T${time}:00${SCHOOL_OFFSET}`
}

export function trialText(lead: Pick<Lead, 'trialClassAt'>): string {
  if (!lead.trialClassAt) return ''
  const date = trialDate(lead.trialClassAt)
  const weekday = new Intl.DateTimeFormat('pt-BR', { weekday: 'short' }).format(new Date(`${date}T12:00:00`)).replace('.', '')
  return `${weekday.charAt(0).toUpperCase()}${weekday.slice(1)} ${date.slice(8, 10)}/${date.slice(5, 7)}`
}

export function upcomingTrials(leads: Lead[], today: string): Lead[] {
  return leads
    .filter((lead) => lead.status === 'scheduled' && lead.trialClassAt !== null && trialDate(lead.trialClassAt) >= today)
    .sort((a, b) => (a.trialClassAt ?? '').localeCompare(b.trialClassAt ?? ''))
}

export function leadSummary(lead: Lead, showTeacher: boolean): string {
  return [lead.instrumentName, showTeacher ? lead.teacherName : null].filter(Boolean).join(' · ')
}

export function confirmationMessage(lead: Lead): string {
  const when = lead.trialClassAt ? `no dia ${trialText(lead).split(' ')[1]} às ${trialTime(lead.trialClassAt)}` : ''
  const details = ['Confirmando sua aula experimental', lead.instrumentName ? `de ${lead.instrumentName}` : '', when].filter(Boolean).join(' ')
  return `Olá, ${lead.name}! Aqui é da escola de música. ${details}. Podemos confirmar?`
}

export function whatsAppUrl(lead: Lead): string | null {
  const digits = (lead.phone ?? '').replace(/\D/g, '')
  if (digits.length < 10) return null
  const number = digits.startsWith('55') && digits.length > 11 ? digits : `55${digits}`
  return `https://wa.me/${number}?text=${encodeURIComponent(confirmationMessage(lead))}`
}
