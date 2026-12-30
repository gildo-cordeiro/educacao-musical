function digitsOf(text: string): string {
  return text.replace(/\D/g, '')
}

export function formatPhone(text: string): string {
  let digits = digitsOf(text).replace(/^0+/, '')
  if (digits.length > 11 && digits.startsWith('55')) digits = digits.slice(2)
  digits = digits.slice(0, 11)
  if (digits.length === 0) return ''
  if (digits.length <= 2) return `(${digits}`
  const area = digits.slice(0, 2)
  const rest = digits.slice(2)
  if (rest.length <= 4) return `(${area}) ${rest}`
  const split = digits.length === 11 ? 5 : 4
  return `(${area}) ${rest.slice(0, split)}-${rest.slice(split)}`
}

export function formatCpf(text: string): string {
  const digits = digitsOf(text).slice(0, 11)
  let out = ''
  for (let index = 0; index < digits.length; index += 1) {
    if (index === 3 || index === 6) out += '.'
    if (index === 9) out += '-'
    out += digits[index]
  }
  return out
}

export function formatCnpj(text: string): string {
  const digits = digitsOf(text).slice(0, 14)
  let out = ''
  for (let index = 0; index < digits.length; index += 1) {
    if (index === 2 || index === 5) out += '.'
    if (index === 8) out += '/'
    if (index === 12) out += '-'
    out += digits[index]
  }
  return out
}

export function ageFrom(birthDate: string, today: string): number {
  const [birthYear = 0, birthMonth = 1, birthDay = 1] = birthDate.split('-').map(Number)
  const [year = 0, month = 1, day = 1] = today.split('-').map(Number)
  const birthdayPassed = month > birthMonth || (month === birthMonth && day >= birthDay)
  return year - birthYear - (birthdayPassed ? 0 : 1)
}
