export class ApiError extends Error {
  constructor(
    readonly status: number,
    message: string,
  ) {
    super(message)
  }
}

export type TokenSource = () => Promise<string | null>

const NETWORK_MESSAGE = 'Não foi possível conectar. Verifique a internet e tente de novo.'
const SERVER_MESSAGE = 'Algo deu errado. Tente de novo em instantes.'
const SESSION_MESSAGE = 'Sua sessão expirou. Entre de novo.'
const FORBIDDEN_MESSAGE = 'Você não tem permissão para isso.'

const CACHE_TTL_MS = 30_000

export class ApiClient {
  role: string | null = null
  private readonly cache = new Map<string, { at: number; value: unknown }>()
  private readonly inflight = new Map<string, Promise<unknown>>()
  private generation = 0

  constructor(
    private readonly baseUrl: string,
    private readonly token: TokenSource,
    private readonly fetcher: typeof fetch = (...args) => fetch(...args),
  ) {}

  get<T>(path: string): Promise<T> {
    const key = `${this.role ?? ''} ${path}`
    const hit = this.cache.get(key)
    if (hit && Date.now() - hit.at < CACHE_TTL_MS) return Promise.resolve(hit.value as T)
    const pending = this.inflight.get(key)
    if (pending) return pending as Promise<T>
    const generation = this.generation
    const fetched = this.request<T>('GET', path)
      .then((value) => {
        if (generation === this.generation) this.cache.set(key, { at: Date.now(), value })
        return value
      })
      .finally(() => {
        if (this.inflight.get(key) === fetched) this.inflight.delete(key)
      })
    this.inflight.set(key, fetched)
    return fetched
  }

  post<T>(path: string, body?: unknown): Promise<T> {
    return this.write<T>('POST', path, body)
  }

  put<T>(path: string, body?: unknown): Promise<T> {
    return this.write<T>('PUT', path, body)
  }

  delete<T>(path: string): Promise<T> {
    return this.write<T>('DELETE', path)
  }

  async postPublic<T>(path: string, body: unknown): Promise<T> {
    let response: Response
    try {
      response = await this.fetcher(`${this.baseUrl}${path}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) })
    } catch {
      throw new ApiError(0, NETWORK_MESSAGE)
    }
    if (!response.ok) throw new ApiError(response.status, await failureMessage(response))
    return (response.status === 204 || response.status === 202 ? undefined : await response.json()) as T
  }

  clearCache(): void {
    this.generation += 1
    this.cache.clear()
    this.inflight.clear()
  }

  private async write<T>(method: string, path: string, body?: unknown): Promise<T> {
    this.clearCache()
    try {
      return await this.request<T>(method, path, body)
    } finally {
      this.clearCache()
    }
  }

  async getBlob(path: string): Promise<Blob | null> {
    const response = await this.send('GET', path)
    return response.status === 204 ? null : response.blob()
  }

  async putBlob(path: string, blob: Blob): Promise<void> {
    this.clearCache()
    try {
      await this.send('PUT', path, blob, blob.type)
    } finally {
      this.clearCache()
    }
  }

  private async request<T>(method: string, path: string, body?: unknown): Promise<T> {
    const response = await this.send(method, path, body === undefined ? undefined : JSON.stringify(body), body === undefined ? undefined : 'application/json')
    if (response.status === 204 || response.status === 202) return undefined as T
    return (await response.json()) as T
  }

  private async send(method: string, path: string, body?: BodyInit, contentType?: string): Promise<Response> {
    const accessToken = await this.token()
    if (!accessToken) throw new ApiError(401, SESSION_MESSAGE)
    const headers: Record<string, string> = { Authorization: `Bearer ${accessToken}` }
    if (this.role) headers['X-Role'] = this.role
    if (contentType) headers['Content-Type'] = contentType

    let response: Response
    try {
      response = await this.fetcher(`${this.baseUrl}${path}`, { method, headers, body })
    } catch {
      throw new ApiError(0, NETWORK_MESSAGE)
    }

    if (!response.ok) throw new ApiError(response.status, await failureMessage(response))
    return response
  }
}

async function failureMessage(response: Response): Promise<string> {
  if (response.status === 401) return SESSION_MESSAGE
  if (response.status === 403) return FORBIDDEN_MESSAGE
  if (response.status >= 500 && response.status !== 503) return SERVER_MESSAGE
  try {
    const data = (await response.json()) as { message?: unknown }
    if (typeof data.message === 'string' && data.message) return data.message
  } catch {
    return SERVER_MESSAGE
  }
  return SERVER_MESSAGE
}
