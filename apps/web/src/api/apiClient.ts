export class ApiError extends Error {
  constructor(
    readonly status: number,
    message: string,
  ) {
    super(message)
  }
}

export type TokenSource = () => Promise<string | null>

const NETWORK_MESSAGE = 'Não foi possível falar com o servidor. Verifique a internet e tente de novo.'
const SERVER_MESSAGE = 'Algo deu errado no servidor. Tente de novo em instantes.'
const SESSION_MESSAGE = 'Sua sessão expirou. Entre de novo.'
const FORBIDDEN_MESSAGE = 'Você não tem permissão para isso.'

export class ApiClient {
  role: string | null = null

  constructor(
    private readonly baseUrl: string,
    private readonly token: TokenSource,
    private readonly fetcher: typeof fetch = (...args) => fetch(...args),
  ) {}

  get<T>(path: string): Promise<T> {
    return this.request<T>('GET', path)
  }

  post<T>(path: string, body?: unknown): Promise<T> {
    return this.request<T>('POST', path, body)
  }

  put<T>(path: string, body?: unknown): Promise<T> {
    return this.request<T>('PUT', path, body)
  }

  delete<T>(path: string): Promise<T> {
    return this.request<T>('DELETE', path)
  }

  async getBlob(path: string): Promise<Blob | null> {
    const response = await this.send('GET', path)
    return response.status === 204 ? null : response.blob()
  }

  async putBlob(path: string, blob: Blob): Promise<void> {
    await this.send('PUT', path, blob, blob.type)
  }

  private async request<T>(method: string, path: string, body?: unknown): Promise<T> {
    const response = await this.send(method, path, body === undefined ? undefined : JSON.stringify(body), body === undefined ? undefined : 'application/json')
    if (response.status === 204) return undefined as T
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
  if (response.status >= 500) return SERVER_MESSAGE
  try {
    const data = (await response.json()) as { message?: unknown }
    if (typeof data.message === 'string' && data.message) return data.message
  } catch {
    return SERVER_MESSAGE
  }
  return SERVER_MESSAGE
}
