import { stackedField } from '@/lib/utils'
import { useCallback, useEffect, useMemo, useRef, useState, type FormEvent } from 'react'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { Skeleton } from '../components/ui/skeleton'
import { Button } from '../components/ui/button'
import { Input } from '../components/ui/input'
import { Label } from '../components/ui/label'
import { formatCnpj, formatPhone } from '../lib/formatters'
import { formatMoneyInput, parseMoneyInput } from '../lib/enrollmentForm'
import { logoProblem, SchoolGateway, type SchoolSettings } from './schoolGateway'

function failureText(failure: unknown, fallback: string): string {
  return failure instanceof ApiError ? failure.message : fallback
}

export function SchoolPage() {
  const { api, profile, activeRole } = useAuth()
  const isOwner = activeRole === 'owner'
  const gateway = useMemo(() => new SchoolGateway(api), [api])
  const [settings, setSettings] = useState<SchoolSettings | null>(null)
  const [logoUrl, setLogoUrl] = useState<string | null>(null)
  const [name, setName] = useState('')
  const [cnpj, setCnpj] = useState('')
  const [city, setCity] = useState('')
  const [phone, setPhone] = useState('')
  const [pixKey, setPixKey] = useState('')
  const [percentage, setPercentage] = useState('')
  const [error, setError] = useState<string | null>(null)
  const [notice, setNotice] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)
  const fileInput = useRef<HTMLInputElement>(null)

  const currentUrl = useRef<string | null>(null)

  const showLogo = useCallback((blob: Blob | null) => {
    if (currentUrl.current) URL.revokeObjectURL(currentUrl.current)
    currentUrl.current = blob ? URL.createObjectURL(blob) : null
    setLogoUrl(currentUrl.current)
  }, [])

  useEffect(
    () => () => {
      if (currentUrl.current) URL.revokeObjectURL(currentUrl.current)
    },
    [],
  )

  const load = useCallback(async () => {
    setError(null)
    try {
      const [loaded, logo] = await Promise.all([gateway.settings(), gateway.logo()])
      setSettings(loaded)
      setName(loaded.name)
      setCnpj(formatCnpj(loaded.cnpj ?? ''))
      setCity(loaded.city ?? '')
      setPhone(formatPhone(loaded.phone ?? ''))
      setPixKey(loaded.pixKey ?? '')
      setPercentage(formatMoneyInput(loaded.defaultPayoutPercentage))
      showLogo(logo)
    } catch (failure) {
      setError(failureText(failure, 'Não foi possível carregar os dados da escola.'))
    }
  }, [gateway, showLogo])

  useEffect(() => {
    if (profile) void load()
  }, [profile, load])

  async function submit(event: FormEvent) {
    event.preventDefault()
    if (!settings) return
    const value = parseMoneyInput(percentage)
    if (isOwner && (value === null || value < 0 || value > 100)) {
      setError('O repasse padrão vai de 0 a 100.')
      return
    }
    setSaving(true)
    setError(null)
    setNotice(null)
    try {
      const profile = {
        name: name.trim(),
        city: city.trim() === '' ? null : city.trim(),
        phone: phone.replace(/\D/g, '') === '' ? null : phone.replace(/\D/g, ''),
        accentColor: settings.accentColor,
      }
      if (isOwner && value !== null) {
        await gateway.save({
          ...profile,
          cnpj: cnpj.replace(/\D/g, '') === '' ? null : cnpj.replace(/\D/g, ''),
          pixKey: pixKey.trim() === '' ? null : pixKey.trim(),
          defaultPayoutPercentage: value,
        })
      } else {
        await gateway.saveProfile(profile)
      }
      setNotice('Dados da escola salvos.')
    } catch (failure) {
      setError(failureText(failure, 'Não foi possível salvar os dados da escola.'))
    }
    setSaving(false)
  }

  async function chooseLogo(input: HTMLInputElement) {
    const file = input.files?.[0]
    input.value = ''
    if (!file) return
    const problem = logoProblem(file)
    if (problem) {
      setError(problem)
      return
    }
    setError(null)
    setNotice(null)
    try {
      await gateway.saveLogo(file)
      showLogo(file)
      setNotice('Logo atualizado.')
    } catch (failure) {
      setError(failureText(failure, 'Não foi possível enviar o logo.'))
    }
  }

  async function removeLogo() {
    setError(null)
    setNotice(null)
    try {
      await gateway.removeLogo()
      showLogo(null)
      setNotice('Logo removido.')
    } catch (failure) {
      setError(failureText(failure, 'Não foi possível remover o logo.'))
    }
  }

  return (
    <main className="flex flex-col gap-6 px-5 md:px-0">
      <h1 className="m-0 font-display text-4xl font-medium tracking-tight md:text-5xl">Dados da escola</h1>
      {error && (
        <div role="alert" className="flex flex-wrap items-center gap-3 text-danger">
          {error}
          {!settings && (
            <Button variant="secondary" onClick={() => void load()}>
              Tentar de novo
            </Button>
          )}
        </div>
      )}
      {notice && (
        <p role="status" className="m-0 rounded-xl border border-line shadow-card bg-surface p-3">
          {notice}
        </p>
      )}
      {!error && !settings && (
        <div role="status" aria-label="Carregando" className="flex max-w-3xl flex-col gap-4 rounded-2xl border border-line shadow-card bg-surface p-6">
          <Skeleton className="size-24 rounded-2xl bg-ink/10" />
          <Skeleton className="h-11 bg-ink/10" />
          <Skeleton className="h-11 bg-ink/10" />
          <Skeleton className="h-11 bg-ink/10" />
        </div>
      )}
      {settings && (
        <form onSubmit={submit} className="flex max-w-3xl flex-col gap-4 rounded-2xl border border-line shadow-card bg-surface p-5 md:p-6">
          <div className="flex items-center gap-4">
            <div className="flex size-24 shrink-0 items-center justify-center overflow-hidden rounded-2xl bg-sidebar text-sm text-sidebar-muted">
              {logoUrl ? <img src={logoUrl} alt="Logo da escola" className="size-full object-contain" /> : 'Sem logo'}
            </div>
            <div className="flex flex-col gap-2">
              <span className="font-semibold">Logo da escola</span>
              <span className="text-[13px] text-muted-foreground">PNG, JPEG ou WebP, até 256 KB</span>
              <div className="flex flex-wrap gap-2">
                <Button type="button" variant="secondary" onClick={() => fileInput.current?.click()}>
                  {logoUrl ? 'Trocar logo' : 'Enviar logo'}
                </Button>
                {logoUrl && (
                  <Button type="button" variant="ghost" onClick={() => void removeLogo()}>
                    Remover
                  </Button>
                )}
              </div>
              <input ref={fileInput} type="file" accept={'image/png,image/jpeg,image/webp'} aria-label="Arquivo do logo" className="hidden" onChange={(event) => void chooseLogo(event.target)} />
            </div>
          </div>
          <Label className={stackedField}>
            Nome da escola
            <Input value={name} onChange={(event) => setName(event.target.value)} />
          </Label>
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
            {isOwner && (
              <Label className={stackedField}>
                CNPJ
                <Input inputMode="numeric" value={cnpj} onChange={(event) => setCnpj(formatCnpj(event.target.value))} />
              </Label>
            )}
            <Label className={stackedField}>
              Cidade
              <Input value={city} onChange={(event) => setCity(event.target.value)} />
            </Label>
          </div>
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
            <Label className={stackedField}>
              Telefone / WhatsApp
              <Input inputMode="tel" value={phone} onChange={(event) => setPhone(formatPhone(event.target.value))} />
            </Label>
            {isOwner && (
              <Label className={stackedField}>
                Chave Pix
                <Input value={pixKey} onChange={(event) => setPixKey(event.target.value)} />
              </Label>
            )}
          </div>
          {isOwner && (
            <Label className={stackedField}>
              Repasse padrão para novos professores (%)
              <Input inputMode="decimal" value={percentage} onChange={(event) => setPercentage(event.target.value)} />
            </Label>
          )}
          <div className="flex justify-end">
            <Button type="submit" disabled={saving}>
              Salvar
            </Button>
          </div>
        </form>
      )}
    </main>
  )
}
