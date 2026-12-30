import { useCallback, useEffect, useMemo, useState } from 'react'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { currentSubscription, isIos, pushSupported, subscribeBrowser, unsubscribeBrowser } from '../lib/browserPush'
import { PushGateway } from '../pages/pushGateway'

export type PushState = 'checking' | 'hidden' | 'install' | 'off' | 'on' | 'denied'

export function usePushNotifications() {
  const { api } = useAuth()
  const gateway = useMemo(() => new PushGateway(api), [api])
  const [state, setState] = useState<PushState>('checking')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)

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

  return { state, busy, error, enable, disable }
}
