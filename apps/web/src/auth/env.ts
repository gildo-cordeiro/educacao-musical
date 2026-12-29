function required(value: string | undefined, name: string): string {
  if (!value) throw new Error(`Falta a variável ${name}.`)
  return value
}

export const env = {
  supabaseUrl: () => required(import.meta.env.VITE_SUPABASE_URL, 'VITE_SUPABASE_URL'),
  supabaseKey: () => required(import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY, 'VITE_SUPABASE_PUBLISHABLE_KEY'),
  apiUrl: () => required(import.meta.env.VITE_API_URL, 'VITE_API_URL'),
}
