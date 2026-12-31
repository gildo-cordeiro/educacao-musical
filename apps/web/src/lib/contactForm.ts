import { normalizePhone } from './phone'

const EMAIL_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]+$/

export function emailProblem(email: string): string | null {
  const value = email.trim()
  if (value === '') return 'Informe o e-mail.'
  if (value.length > 254 || !EMAIL_PATTERN.test(value)) return 'Esse e-mail não parece certo. Confira e tente de novo.'
  return null
}

export function phoneProblem(phone: string): string | null {
  if (phone.trim() === '') return 'Informe o celular.'
  return normalizePhone(phone) ? null : 'Informe o celular com DDD.'
}
