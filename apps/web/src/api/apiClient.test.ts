import { describe, expect, it, vi } from 'vitest'
import { ApiClient, ApiError } from './apiClient'

function clientWith(response: Response | Error, token: string | null = 'jwt') {
  const fetcher = vi.fn(async () => {
    if (response instanceof Error) throw response
    return response
  })
  const client = new ApiClient('https://api.test', async () => token, fetcher as unknown as typeof fetch)
  return { client, fetcher }
}

function freshClient() {
  const fetcher = vi.fn(async () => Response.json({ ok: true }))
  return { client: new ApiClient('https://api.test', async () => 'jwt', fetcher as unknown as typeof fetch), fetcher }
}

describe('ApiClient', () => {
  it('sends the bearer token and the active role', async () => {
    const { client, fetcher } = clientWith(Response.json({ ok: true }))
    client.role = 'owner'
    await client.get('/profile')
    const [url, init] = fetcher.mock.calls[0] as unknown as [string, RequestInit]
    expect(url).toBe('https://api.test/profile')
    expect(init.headers).toMatchObject({ Authorization: 'Bearer jwt', 'X-Role': 'owner' })
  })

  it('shows the Portuguese message of a 4xx answer', async () => {
    const { client } = clientWith(Response.json({ message: 'Esta mensalidade já foi paga.' }, { status: 409 }))
    await expect(client.post('/invoices/1/payment', {})).rejects.toMatchObject({
      status: 409,
      message: 'Esta mensalidade já foi paga.',
    })
  })

  it('uses its own text for 401, 403 and 500', async () => {
    for (const status of [401, 403, 500]) {
      const { client } = clientWith(Response.json({ message: 'English text' }, { status }))
      const error = await client.get('/x').catch((e: unknown) => e)
      expect(error).toBeInstanceOf(ApiError)
      expect((error as ApiError).message).not.toBe('English text')
    }
  })

  it('answers 401 without calling the API when there is no session', async () => {
    const { client, fetcher } = clientWith(Response.json({}), null)
    await expect(client.get('/profile')).rejects.toMatchObject({ status: 401 })
    expect(fetcher).not.toHaveBeenCalled()
  })

  it('reports a network failure', async () => {
    const { client } = clientWith(new TypeError('fail'))
    await expect(client.get('/profile')).rejects.toMatchObject({ status: 0 })
  })

  describe('public calls', () => {
    it('posts without a token and accepts an empty answer', async () => {
      const { client, fetcher } = clientWith(new Response(null, { status: 202 }), null)
      await expect(client.postPublic('/password-reset/request', { login: 'a@b.com' })).resolves.toBeUndefined()
      const [url, init] = fetcher.mock.calls[0] as unknown as [string, RequestInit]
      expect(url).toBe('https://api.test/password-reset/request')
      expect(init.headers).toEqual({ 'Content-Type': 'application/json' })
      expect(init.body).toBe(JSON.stringify({ login: 'a@b.com' }))
    })

    it('shows the Portuguese message of a refusal', async () => {
      const { client } = clientWith(Response.json({ message: 'Este link venceu ou já foi usado.' }, { status: 400 }), null)
      await expect(client.postPublic('/password-reset/confirm', {})).rejects.toMatchObject({ status: 400, message: 'Este link venceu ou já foi usado.' })
    })

    it('keeps the text of a 503 that explains what is missing', async () => {
      const { client } = clientWith(Response.json({ message: 'O envio de e-mails ainda não está ligado.' }, { status: 503 }), null)
      await expect(client.postPublic('/x', {})).rejects.toMatchObject({ status: 503, message: 'O envio de e-mails ainda não está ligado.' })
    })

    it('reports a network failure', async () => {
      const { client } = clientWith(new TypeError('fail'), null)
      await expect(client.postPublic('/password-reset/request', {})).rejects.toMatchObject({ status: 0 })
    })
  })

  describe('read cache', () => {
    it('answers a repeated read from memory and shares a read already in flight', async () => {
      const { client, fetcher } = freshClient()
      const first = client.get('/invoices')
      const second = client.get('/invoices')
      await Promise.all([first, second])
      await client.get('/invoices')
      expect(fetcher).toHaveBeenCalledTimes(1)
    })

    it('keeps one entry per path and per role', async () => {
      const { client, fetcher } = freshClient()
      await client.get('/a')
      await client.get('/b')
      client.role = 'teacher'
      await client.get('/a')
      expect(fetcher).toHaveBeenCalledTimes(3)
    })

    it('forgets everything after a write, even a failed one', async () => {
      const { client, fetcher } = freshClient()
      await client.get('/invoices')
      await client.post('/invoices/1/payment', {})
      await client.get('/invoices')
      expect(fetcher).toHaveBeenCalledTimes(3)
    })

    it('forgets everything after a file upload', async () => {
      const { client, fetcher } = freshClient()
      await client.get('/school')
      await client.putBlob('/school/logo', new Blob(['x'], { type: 'image/png' }))
      await client.get('/school')
      expect(fetcher).toHaveBeenCalledTimes(3)
    })

    it('does not cache a failure', async () => {
      const failing = vi.fn(async () => Response.json({}, { status: 500 }))
      const client = new ApiClient('https://api.test', async () => 'jwt', failing as unknown as typeof fetch)
      await client.get('/x').catch(() => undefined)
      await client.get('/x').catch(() => undefined)
      expect(failing).toHaveBeenCalledTimes(2)
    })

    it('drops an answer that was already in flight when the cache was cleared', async () => {
      const { client, fetcher } = freshClient()
      const reading = client.get('/invoices')
      client.clearCache()
      await reading
      await client.get('/invoices')
      expect(fetcher).toHaveBeenCalledTimes(2)
    })
  })
})
