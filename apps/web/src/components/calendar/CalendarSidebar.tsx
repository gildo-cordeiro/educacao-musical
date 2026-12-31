import { Repeat } from 'lucide-react'
import { useId } from 'react'
import { Checkbox } from '../ui/checkbox'
import { Label } from '../ui/label'
import { Switch } from '../ui/switch'
import { MiniCalendar } from './MiniCalendar'

export interface TeacherChoice {
  id: number
  name: string
}

interface CalendarSidebarProps {
  date: string
  today: string
  highlightWeek: boolean
  hasClasses: (date: string) => boolean
  onPick: (date: string) => void
  teachers: TeacherChoice[]
  hiddenTeachers: ReadonlySet<number>
  onToggleTeacher: (id: number) => void
  showFree: boolean
  onShowFree: (value: boolean) => void
  showInactive: boolean
  onShowInactive: (value: boolean) => void
  isOwner: boolean
  canFilterTeachers?: boolean
}

const SAMPLE = 'inline-block h-3.5 w-[22px] shrink-0 rounded-[5px]'

export function CalendarSidebar(props: CalendarSidebarProps) {
  const id = useId()
  const { teachers, hiddenTeachers, isOwner, canFilterTeachers = isOwner } = props
  return (
    <aside aria-label="Filtros do calendário" className="hidden flex-col gap-3.5 lg:flex">
      <MiniCalendar date={props.date} today={props.today} highlightWeek={props.highlightWeek} hasClasses={props.hasClasses} onPick={props.onPick} />
      <div className="rounded-2xl border border-line bg-surface p-3.5 shadow-card">
        {canFilterTeachers && teachers.length > 0 && (
          <>
            <h2 className="m-0 mb-1 text-[11px] font-semibold tracking-widest text-muted-foreground uppercase">Professores</h2>
            {teachers.map((teacher) => (
              <Label key={teacher.id} className="min-h-8 flex-row items-center gap-2.5 text-sm font-normal">
                <Checkbox checked={!hiddenTeachers.has(teacher.id)} onCheckedChange={() => props.onToggleTeacher(teacher.id)} />
                {teacher.name}
              </Label>
            ))}
          </>
        )}
        <h2 className="m-0 mt-3 mb-1 text-[11px] font-semibold tracking-widest text-muted-foreground uppercase first:mt-0">Mostrar</h2>
        <Label htmlFor={`${id}-free`} className="min-h-9 flex-row items-center gap-2.5 text-sm font-normal">
          <Switch id={`${id}-free`} checked={props.showFree} onCheckedChange={props.onShowFree} />
          Horários livres
        </Label>
        {isOwner && (
          <Label htmlFor={`${id}-off`} className="min-h-9 flex-row items-center gap-2.5 text-sm font-normal">
            <Switch id={`${id}-off`} checked={props.showInactive} onCheckedChange={props.onShowInactive} />
            Desativados
          </Label>
        )}
      </div>
      <div className="rounded-2xl border border-line bg-surface p-3.5 shadow-card">
        <h2 className="m-0 mb-2 text-[11px] font-semibold tracking-widest text-muted-foreground uppercase">Legenda</h2>
        <ul className="m-0 flex list-none flex-col gap-2 p-0 text-[13px] text-muted-foreground">
          <li className="flex items-center gap-2.5">
            <span className={`${SAMPLE} border border-ink/40 bg-primary`} />
            Aula do horário fixo
          </li>
          <li className="flex items-center gap-2.5">
            <span className={`${SAMPLE} border border-ink/40 border-l-[6px] border-l-accent-strong bg-surface`} />
            Aula experimental
          </li>
          <li className="flex items-center gap-2.5">
            <span className={`${SAMPLE} border border-ink/30 bg-primary/35`} />
            Reposição (só neste dia)
          </li>
          <li className="flex items-center gap-2.5">
            <span className={`${SAMPLE} border border-ink/30 bg-primary/35`} />
            Aula movida (só neste dia)
          </li>
          <li className="flex items-center gap-2.5">
            <span className={`${SAMPLE} border-[1.5px] border-dashed border-accent-strong`} />
            Horário livre
          </li>
          <li className="flex items-center gap-2.5">
            <span className={`${SAMPLE} border border-line-strong bg-neutral-soft`} />
            Aula cancelada
          </li>
          {isOwner && (
            <li className="flex items-center gap-2.5">
              <span className={`${SAMPLE} border border-dashed border-line-strong bg-[repeating-linear-gradient(135deg,var(--color-neutral-soft)_0_4px,var(--color-surface)_4px_8px)]`} />
              Horário desativado
            </li>
          )}
          <li className="flex items-center gap-2.5">
            <Repeat size={14} className="mx-1 shrink-0" aria-hidden="true" />
            Repete toda semana
          </li>
        </ul>
      </div>
    </aside>
  )
}
