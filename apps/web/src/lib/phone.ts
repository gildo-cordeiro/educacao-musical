const TEACHER_LOGIN_DOMAIN = 'tel.invalid'

export function normalizePhone(phone: string): string | null {
  let digits = phone.replace(/\D/g, '').replace(/^0+/, '')
  if (digits.length === 10 || digits.length === 11) digits = `55${digits}`
  return /^55\d{10,11}$/.test(digits) ? digits : null
}

export function loginEmail(input: string): string | null {
  if (input.includes('@')) return input.trim().toLowerCase()
  const digits = normalizePhone(input)
  return digits ? `${digits}@${TEACHER_LOGIN_DOMAIN}` : null
}
