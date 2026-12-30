import { Banknote, House, CalendarDays, ClipboardList, Clock, GraduationCap, School, UserPlus, Music, Users, Wallet, type LucideIcon } from 'lucide-react'

export const NAV_ICONS: Record<string, LucideIcon> = {
  '/inicio': House,
  '/alunos': Users,
  '/professores': GraduationCap,
  '/interessados': UserPlus,
  '/escola': School,
  '/catalogo': Music,
  '/matriculas': ClipboardList,
  '/horarios': Clock,
  '/aulas': CalendarDays,
  '/mensalidades': Banknote,
  '/repasses': Wallet,
}
