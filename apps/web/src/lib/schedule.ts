const WEEKDAYS = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb']

export function slotLabel(weekday: number, startTime: string): string {
  return `${WEEKDAYS[weekday] ?? '?'} ${startTime.slice(0, 5)}`
}
