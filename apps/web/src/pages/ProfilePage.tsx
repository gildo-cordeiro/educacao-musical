import { useCallback, useEffect, useState, type ReactNode } from 'react'
import { useAuth } from '../auth/AuthProvider'
import { ContactModal, type ContactKind } from '../components/ContactModal'
import { PasswordModal } from '../components/PasswordModal'
import { RenameModal } from '../components/RenameModal'
import { Badge } from '../components/ui/badge'
import { Button } from '../components/ui/button'
import { Skeleton } from '../components/ui/skeleton'
import { formatPhone } from '../lib/formatters'
import { isPhoneLoginEmail } from '../lib/passwordForm'
import { roleLabel } from '../nav/navigation'

interface ProfileEmail {
  email: string | null
  confirmed: boolean
  viaPhone: boolean
}

type Dialog = 'name' | 'password' | ContactKind | null

const CARD = 'flex flex-col overflow-hidden rounded-2xl border border-line bg-surface shadow-card'

function Row({ label, note, children, action }: { label: string; note?: string; children: ReactNode; action: ReactNode }) {
  return (
    <div className="flex items-center justify-between gap-3 border-t border-line px-4 py-3 first:border-t-0">
      <div className="min-w-0">
        <div className="text-[13px] font-semibold text-muted-foreground">{label}</div>
        <div className="flex flex-wrap items-center gap-2 text-[15px] font-medium break-words">{children}</div>
        {note && <div className="text-[13px] text-muted-foreground">{note}</div>}
      </div>
      {action}
    </div>
  )
}

export function ProfilePage() {
  const { api, profile, activeRole, session, renameSelf, changePassword, changePhone, saveEmail } = useAuth()
  const [dialog, setDialog] = useState<Dialog>(null)
  const [contact, setContact] = useState<ProfileEmail | null>(null)
  const [error, setError] = useState<string | null>(null)
  const login = session?.user.email ?? ''
  const phoneLogin = isPhoneLoginEmail(login)

  const load = useCallback(async () => {
    if (!phoneLogin) return
    try {
      setContact(await api.get<ProfileEmail>('/profile/email'))
      setError(null)
    } catch {
      setError('Não foi possível carregar o seu e-mail. Verifique a internet.')
    }
  }, [api, phoneLogin])

  useEffect(() => {
    void load()
  }, [load])

  if (!profile) return null
  const close = () => setDialog(null)
  const email = phoneLogin ? (contact?.email ?? null) : login

  return (
    <main className="flex flex-col gap-4 px-5 md:max-w-xl md:px-0">
      <div>
        <h1 className="m-0 font-display text-4xl font-medium tracking-tight">Meu perfil</h1>
        <p className="mt-1.5 mb-0 text-muted-foreground">
          {roleLabel(activeRole)}
          {profile.schoolName ? ` · ${profile.schoolName}` : ''}
        </p>
      </div>
      {error && (
        <div role="alert" className="flex flex-wrap items-center gap-3 text-danger">
          {error}
          <Button variant="secondary" onClick={() => void load()}>
            Tentar de novo
          </Button>
        </div>
      )}
      <section aria-label="Meus dados" className="flex flex-col gap-1.5">
        <h2 className="m-0 text-xs font-semibold uppercase tracking-widest text-muted-foreground">Meus dados</h2>
        <div className={CARD}>
          <Row
            label="Nome"
            action={
              <Button variant="outline" aria-label="Mudar nome" onClick={() => setDialog('name')}>
                Mudar
              </Button>
            }
          >
            {profile.name}
          </Row>
          {phoneLogin && (
            <Row
              label="Celular"
              note="É o seu login."
              action={
                <Button variant="outline" aria-label="Mudar celular" onClick={() => setDialog('phone')}>
                  Mudar
                </Button>
              }
            >
              {formatPhone(login.split('@')[0] ?? '')}
            </Row>
          )}
          <Row
            label="E-mail"
            note={phoneLogin ? 'Usamos para mandar o link de nova senha.' : 'É o seu login.'}
            action={
              <Button variant="outline" aria-label={email ? 'Mudar e-mail' : 'Cadastrar e-mail'} disabled={phoneLogin && !contact} onClick={() => setDialog('email')}>
                {email ? 'Mudar' : 'Cadastrar'}
              </Button>
            }
          >
            {phoneLogin && !contact ? <Skeleton className="h-5 w-40" /> : (email ?? 'Nenhum e-mail cadastrado')}
            {phoneLogin && email && <Badge variant={contact?.confirmed ? 'success' : 'warning'}>{contact?.confirmed ? 'Confirmado' : 'Falta confirmar'}</Badge>}
          </Row>
        </div>
      </section>
      <section aria-label="Senha" className="flex flex-col gap-1.5">
        <h2 className="m-0 text-xs font-semibold uppercase tracking-widest text-muted-foreground">Senha</h2>
        <div className={CARD}>
          <Row
            label="Senha"
            action={
              <Button variant="outline" aria-label="Mudar senha" onClick={() => setDialog('password')}>
                Mudar
              </Button>
            }
          >
            ••••••••
          </Row>
        </div>
      </section>
      {dialog === 'name' && (
        <RenameModal
          current={profile.name}
          onClose={close}
          onSave={async (name) => {
            const failure = await renameSelf(name)
            if (!failure) close()
            return failure
          }}
        />
      )}
      {dialog === 'password' && <PasswordModal onSave={changePassword} onClose={close} />}
      {dialog === 'phone' && <ContactModal kind="phone" isLogin current={formatPhone(login.split('@')[0] ?? '')} onSave={changePhone} onClose={close} />}
      {dialog === 'email' && (
        <ContactModal
          kind="email"
          isLogin={!phoneLogin}
          current={email}
          onSave={async (value, currentPassword) => {
            const failure = await saveEmail(value, currentPassword)
            if (!failure) void load()
            return failure
          }}
          onClose={close}
        />
      )}
    </main>
  )
}
