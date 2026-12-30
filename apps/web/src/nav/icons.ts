import { Banknote, ClipboardList, Clock, Users, Wallet, type LucideIcon } from 'lucide-react'

export const NAV_ICONS: Record<string, LucideIcon> = {
  '/alunos': Users,
  '/matriculas': ClipboardList,
  '/horarios': Clock,
  '/mensalidades': Banknote,
  '/repasses': Wallet,
}
