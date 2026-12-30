export interface BrowserSubscription {
  endpoint: string
  p256dh: string
  auth: string
}

export function toBase64Url(buffer: ArrayBuffer): string {
  let text = ''
  for (const byte of new Uint8Array(buffer)) text += String.fromCharCode(byte)
  return btoa(text).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '')
}

export function fromBase64Url(text: string): Uint8Array<ArrayBuffer> {
  const padded = text.replace(/-/g, '+').replace(/_/g, '/').padEnd(Math.ceil(text.length / 4) * 4, '=')
  const raw = atob(padded)
  const bytes = new Uint8Array(new ArrayBuffer(raw.length))
  for (let index = 0; index < raw.length; index += 1) bytes[index] = raw.charCodeAt(index)
  return bytes
}

export function isIos(): boolean {
  const { userAgent, platform, maxTouchPoints } = navigator
  return /iPhone|iPad|iPod/.test(userAgent) || (platform === 'MacIntel' && maxTouchPoints > 1)
}

export function pushSupported(): boolean {
  return 'serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window
}

export function registerServiceWorker(): void {
  if ('serviceWorker' in navigator) {
    navigator.serviceWorker.register('/sw.js').catch(() => undefined)
  }
}

function read(subscription: PushSubscription): BrowserSubscription {
  const p256dh = subscription.getKey('p256dh')
  const auth = subscription.getKey('auth')
  if (!p256dh || !auth) throw new Error('missing keys')
  return { endpoint: subscription.endpoint, p256dh: toBase64Url(p256dh), auth: toBase64Url(auth) }
}

async function manager(): Promise<PushManager> {
  const registration = await navigator.serviceWorker.ready
  return registration.pushManager
}

export async function currentSubscription(): Promise<BrowserSubscription | null> {
  const subscription = await (await manager()).getSubscription()
  return subscription ? read(subscription) : null
}

export async function subscribeBrowser(publicKey: string): Promise<BrowserSubscription> {
  const subscription = await (await manager()).subscribe({ userVisibleOnly: true, applicationServerKey: fromBase64Url(publicKey) })
  return read(subscription)
}

export async function unsubscribeBrowser(): Promise<void> {
  const subscription = await (await manager()).getSubscription()
  await subscription?.unsubscribe()
}
