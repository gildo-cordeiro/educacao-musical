import { Mail } from 'lucide-react'
import { useEffect, useState } from 'react'
import { Link } from 'react-router'
import { useAuth } from '../auth/AuthProvider'
import { brand } from '../brand'
import { Button } from './ui/button'

const DISMISSED_PREFIX = `${brand.storageKeyPrefix}.emailNoticeDismissedAt`
const QUIET_DAYS = 30
const DAY_MS = 24 * 60 * 60 * 1000

interface ProfileEmail {
  email: string | null
  confirmed: boolean
  viaPhone: boolean
}

export function isDismissed(stored: string | null, now: number): boolean {
  const at = Number(stored)
  return Number.isFinite(at) && at > 0 && now - at < QUIET_DAYS * DAY_MS
}

function writeDismissed(key: string) {
  try {
    localStorage.setItem(key, String(Date.now()))
  } catch {
    return
  }
}

function readDismissed(key: string): string | null {
  try {
    return localStorage.getItem(key)
  } catch {
    return null
  }
}

export function EmailNoticeCard() {
  const { api, session } = useAuth()
  const [contact, setContact] = useState<ProfileEmail | null>(null)
  const userId = session?.user.id
  const dismissedKey = `${DISMISSED_PREFIX}.${userId ?? ''}`
  const [hidden, setHidden] = useState(() => isDismissed(readDismissed(dismissedKey), Date.now()))

  useEffect(() => {
    if (hidden || !userId) return
    let active = true
    api
      .get<ProfileEmail>('/profile/email')
      .then((value) => active && setContact(value))
      .catch(() => undefined)
    return () => {
      active = false
    }
  }, [api, hidden, userId])

  if (hidden || !contact || !contact.viaPhone || contact.confirmed) return null

  function dismiss() {
    writeDismissed(dismissedKey)
    setHidden(true)
  }

  const title = contact.email ? 'Falta confirmar o seu e-mail' : 'Cadastre um e-mail para poder recuperar a sua senha'
  const hint = contact.email
    ? 'Toque no link que enviamos para o seu e-mail. Assim você consegue criar uma nova senha se esquecer a atual.'
    : 'Se esquecer a senha, é por ele que você cria uma nova, sem precisar pedir ao administrador.'

  return (
    <section className="flex flex-wrap items-center justify-between gap-4 rounded-2xl border border-line bg-surface p-4 shadow-card md:px-5" aria-label="E-mail da conta">
      <div className="flex min-w-0 flex-1 items-center gap-3.5">
        <span className="flex size-11 shrink-0 items-center justify-center rounded-xl bg-primary">
          <Mail size={22} strokeWidth={1.8} aria-hidden="true" />
        </span>
        <div className="min-w-0">
          <h2 className="m-0 text-[15.5px] font-bold">{title}</h2>
          <p className="m-0 text-[13.5px] leading-snug text-muted-foreground">{hint}</p>
        </div>
      </div>
      <div className="flex gap-2">
        <Button variant="ghost" onClick={dismiss}>
          Agora não
        </Button>
        <Button asChild>
          <Link to="/perfil">{contact.email ? 'Ver meu perfil' : 'Cadastrar e-mail'}</Link>
        </Button>
      </div>
    </section>
  )
}
