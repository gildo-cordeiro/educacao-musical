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
})
