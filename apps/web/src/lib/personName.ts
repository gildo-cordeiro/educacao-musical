export const MAX_NAME = 60

export function nameProblem(name: string): string | null {
  const trimmed = name.trim()
  if (trimmed === '') return 'Informe seu nome.'
  if (trimmed.length > MAX_NAME) return `Use no máximo ${MAX_NAME} letras no nome.`
  return null
}
