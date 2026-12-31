export const MIN_PASSWORD = 6

export function passwordProblem(password: string, confirmation: string): string | null {
  if (password.length < MIN_PASSWORD) return `Use pelo menos ${MIN_PASSWORD} caracteres.`
  if (password !== confirmation) return 'As senhas não são iguais.'
  return null
}

export function isPhoneLoginEmail(email: string): boolean {
  return email.endsWith('@tel.invalid')
}

export function passwordSaveMessage(error: { code?: string }): string {
  if (error.code === 'same_password') return 'A senha nova precisa ser diferente da que você usa hoje.'
  if (error.code === 'weak_password') return 'Essa senha é fácil de adivinhar. Escolha outra, com letras e números.'
  return 'Não foi possível salvar a senha. Tente de novo.'
}
