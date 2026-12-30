import type { StudentLesson } from '../pages/studentsGateway'
import type { SituationVariant } from './lessons'

export function lessonOutcome(lesson: StudentLesson): { label: string; variant: SituationVariant } {
  if (lesson.attendance === 'present') return { label: 'Presente', variant: 'success' }
  if (lesson.attendance === 'absent') return { label: 'Faltou', variant: 'danger' }
  if (lesson.attendance === 'absent_makeup') return { label: 'Faltou, com reposição', variant: 'warning' }
  if (lesson.lessonStatus === 'cancelled') return { label: 'Cancelada', variant: 'neutral' }
  return { label: 'Sem registro', variant: 'neutral' }
}

export function lessonText(lesson: StudentLesson): string | null {
  const parts = [lesson.report, lesson.note].filter((part): part is string => !!part?.trim())
  return parts.length > 0 ? parts.join(' · ') : null
}
