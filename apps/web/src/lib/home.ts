import type { Attention } from '../pages/homeGateway'

export function greeting(hour: number): string {
  if (hour < 12) return 'Bom dia'
  if (hour < 18) return 'Boa tarde'
  return 'Boa noite'
}

export function firstName(name: string): string {
  return name.trim().split(/\s+/)[0] ?? ''
}

export function plural(count: number, one: string, many: string): string {
  return `${count} ${count === 1 ? one : many}`
}

export function attentionBadge(item: Attention): { text: string; late: boolean } | null {
  if (item.kind === 'overdue_invoice') return { text: plural(item.daysLate, 'dia', 'dias'), late: true }
  if (item.kind === 'due_invoice') return { text: 'Hoje', late: false }
  return null
}

export function hourLabel(time: string): string {
  const [hour = '', minute = '00'] = time.split(':')
  return minute === '00' ? `${Number(hour)}h` : `${Number(hour)}h${minute}`
}

export function alertText(overdue: number, dueToday: number): string | null {
  const parts: string[] = []
  if (overdue > 0) parts.push(`${plural(overdue, 'mensalidade atrasada', 'mensalidades atrasadas')}`)
  if (dueToday > 0) parts.push(`${dueToday} ${dueToday === 1 ? 'vence' : 'vencem'} hoje`)
  return parts.length === 0 ? null : parts.join(' e ')
}
