import { Bell, Check } from 'lucide-react'
import { useCallback, useEffect, useMemo, useState } from 'react'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { currentSubscription, isIos, pushSupported, subscribeBrowser, unsubscribeBrowser } from '../lib/browserPush'
import { PushGateway } from '../pages/pushGateway'
import { Button } from './ui/button'

type State = 'checking' | 'hidden' | 'install' | 'off' | 'on' | 'denied'

const CARD = 'flex flex-wrap items-center justify-between gap-4 rounded-2xl border-[1.5px] border-ink bg-surface p-4 md:px-5'

function Heading({ icon, title, hint }: { icon: 'bell' | 'check'; title: string; hint?: string }) {
  const Icon = icon === 'bell' ? Bell : Check
  return (
    <div className="flex min-w-0 flex-1 items-center gap-3.5">
      <span className="flex size-11 shrink-0 items-center justify-center rounded-xl border-[1.5px] border-ink bg-primary">
        <Icon size={22} strokeWidth={1.8} aria-hidden="true" />
      </span>
      <div className="min-w-0">
        <h2 className="m-0 text-[15.5px] font-bold">{title}</h2>
        {hint && <p className="m-0 text-[13.5px] leading-snug text-muted-foreground">{hint}</p>}
      </div>
    </div>
  )
}

export function NotificationsCard({ teacher }: { teacher: boolean }) {
  const { api } = useAuth()
  const gateway = useMemo(() => new PushGateway(api), [api])
  const [state, setState] = useState<State>('checking')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const topic = teacher ? 'suas aulas do dia' : 'mensalidades, repasses e aulas do dia'

  const refresh = useCallback(async () => {
    if (!pushSupported()) {
      setState(isIos() ? 'install' : 'hidden')
      return
    }
    if (Notification.permission === 'denied') {
      setState('denied')
      return
    }
    try {
      setState((await currentSubscription()) ? 'on' : 'off')
    } catch {
      setState('hidden')
    }
  }, [])

  useEffect(() => {
    void refresh()
  }, [refresh])

  async function enable() {
    setBusy(true)
    setError(null)
    try {
      if ((await Notification.requestPermission()) !== 'granted') {
        setState(Notification.permission === 'denied' ? 'denied' : 'off')
      } else {
        await gateway.save(await subscribeBrowser(await gateway.publicKey()))
        setState('on')
      }
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : 'Não foi possível ativar os avisos. Tente de novo.')
    }
    setBusy(false)
  }

  async function disable() {
    setBusy(true)
    setError(null)
    try {
      const subscription = await currentSubscription()
      if (subscription) await gateway.remove(subscription.endpoint)
      await unsubscribeBrowser()
      setState('off')
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : 'Não foi possível desativar os avisos. Tente de novo.')
    }
    setBusy(false)
  }

  if (state === 'checking' || state === 'hidden') return null

  return (
    <section className={CARD} aria-label="Avisos no celular">
      {state === 'off' && (
        <>
          <Heading icon="bell" title="Receba o resumo do dia às 8h" hint={`Veja ${topic} direto no celular.`} />
          <Button disabled={busy} onClick={() => void enable()}>
            Ativar avisos
          </Button>
        </>
      )}
      {state === 'on' && (
        <>
          <Heading icon="check" title="Avisos ativados neste celular" hint="Você recebe o resumo todo dia às 8h." />
          <Button variant="secondary" disabled={busy} onClick={() => void disable()}>
            Desativar
          </Button>
        </>
      )}
      {state === 'denied' && (
        <Heading icon="bell" title="Os avisos estão bloqueados" hint="Libere as notificações deste site nas configurações do navegador e volte aqui." />
      )}
      {state === 'install' && (
        <div className="flex min-w-0 flex-1 items-start gap-3.5">
          <span className="flex size-11 shrink-0 items-center justify-center rounded-xl border-[1.5px] border-ink bg-primary">
            <Bell size={22} strokeWidth={1.8} aria-hidden="true" />
          </span>
          <div>
            <h2 className="m-0 text-[15.5px] font-bold">Para receber avisos, instale o app</h2>
            <ol className="mt-1 mb-0 pl-5 text-[13.5px] leading-relaxed text-muted-foreground">
              <li>Toque em Compartilhar no Safari.</li>
              <li>Escolha "Adicionar à Tela de Início".</li>
              <li>Abra o app pelo ícone e ative os avisos.</li>
            </ol>
          </div>
        </div>
      )}
      {error && (
        <p role="alert" className="m-0 w-full text-sm text-danger">
          {error}
        </p>
      )}
    </section>
  )
}
