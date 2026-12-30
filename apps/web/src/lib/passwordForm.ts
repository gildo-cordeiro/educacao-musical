export const MIN_PASSWORD = 6

export function passwordProblem(password: string, confirmation: string): string | null {
  if (password.length < MIN_PASSWORD) return `Use pelo menos ${MIN_PASSWORD} caracteres.`
  if (password !== confirmation) return 'As senhas não são iguais.'
  return null
}

export function isPhoneLoginEmail(email: string): boolean {
  return email.endsWith('@tel.invalid')
}
