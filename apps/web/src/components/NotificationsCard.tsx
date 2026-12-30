import { Bell } from 'lucide-react'
import { usePushNotifications } from './usePushNotifications'
import { Button } from './ui/button'

const CARD = 'flex flex-wrap items-center justify-between gap-4 rounded-2xl border border-line bg-surface p-4 shadow-card md:px-5'

function Heading({ title, hint }: { title: string; hint?: string }) {
  return (
    <div className="flex min-w-0 flex-1 items-center gap-3.5">
      <span className="flex size-11 shrink-0 items-center justify-center rounded-xl bg-primary">
        <Bell size={22} strokeWidth={1.8} aria-hidden="true" />
      </span>
      <div className="min-w-0">
        <h2 className="m-0 text-[15.5px] font-bold">{title}</h2>
        {hint && <p className="m-0 text-[13.5px] leading-snug text-muted-foreground">{hint}</p>}
      </div>
    </div>
  )
}

export function NotificationsCard({ teacher }: { teacher: boolean }) {
  const { state, busy, error, enable } = usePushNotifications()
  const topic = teacher ? 'suas aulas do dia' : 'mensalidades, repasses e aulas do dia'

  if (state === 'checking' || state === 'hidden' || state === 'on') return null

  return (
    <section className={CARD} aria-label="Avisos no celular">
      {state === 'off' && (
        <>
          <Heading title="Receba o resumo do dia às 8h" hint={`Veja ${topic} direto no celular.`} />
          <Button disabled={busy} onClick={() => void enable()}>
            Ativar avisos
          </Button>
        </>
      )}
      {state === 'denied' && (
        <Heading title="Os avisos estão bloqueados" hint="Libere as notificações deste site nas configurações do navegador e volte aqui." />
      )}
      {state === 'install' && (
        <div className="flex min-w-0 flex-1 items-start gap-3.5">
          <span className="flex size-11 shrink-0 items-center justify-center rounded-xl bg-primary">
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
