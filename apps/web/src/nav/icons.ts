import { Banknote, House, ShieldCheck, CalendarDays, ClipboardList, GraduationCap, School, UserPlus, Music, Users, Wallet, type LucideIcon } from 'lucide-react'

export const NAV_ICONS: Record<string, LucideIcon> = {
  '/inicio': House,
  '/alunos': Users,
  '/professores': GraduationCap,
  '/interessados': UserPlus,
  '/escola': School,
  '/catalogo': Music,
  '/matriculas': ClipboardList,
  '/aulas': CalendarDays,
  '/mensalidades': Banknote,
  '/repasses': Wallet,
  '/meus-repasses': Wallet,
  '/permissoes': ShieldCheck,
}
