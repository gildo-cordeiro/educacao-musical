import type { ApiClient } from '../api/apiClient'

export interface MoneyTotal {
  count: number
  total: number
}

export interface Attention {
  kind: 'overdue_invoice' | 'due_invoice' | 'payout'
  title: string
  detail: string
  dueDate: string | null
  daysLate: number
  amount: number
}

export interface TodayLesson {
  id: number
  startTime: string
  roomName: string
  teacherName: string
  status: string
  students: number
}

export interface TodayTrial {
  id: number
  name: string
  time: string
  instrumentName: string | null
  teacherName: string | null
}

export interface HomeSummary {
  date: string
  money: { overdue: MoneyTotal; dueToday: MoneyTotal; payoutsToPay: MoneyTotal } | null
  attention: Attention[]
  lessons: TodayLesson[]
  trials: TodayTrial[]
}

export class HomeGateway {
  constructor(private readonly api: ApiClient) {}

  summary(): Promise<HomeSummary> {
    return this.api.get('/home')
  }
}
