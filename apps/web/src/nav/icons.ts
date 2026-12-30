import { Banknote, CalendarDays, ClipboardList, Clock, GraduationCap, Music, Users, Wallet, type LucideIcon } from 'lucide-react'

export const NAV_ICONS: Record<string, LucideIcon> = {
  '/alunos': Users,
  '/professores': GraduationCap,
  '/catalogo': Music,
  '/matriculas': ClipboardList,
  '/horarios': Clock,
  '/aulas': CalendarDays,
  '/mensalidades': Banknote,
  '/repasses': Wallet,
}
