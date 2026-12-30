import type { ApiClient } from '../api/apiClient'
import type { BrowserSubscription } from '../lib/browserPush'

export class PushGateway {
  constructor(private readonly api: ApiClient) {}

  async publicKey(): Promise<string> {
    const response = await this.api.get<{ publicKey: string }>('/push/public-key')
    return response.publicKey
  }

  async save(subscription: BrowserSubscription): Promise<void> {
    await this.api.put('/push/subscription', subscription)
  }

  async remove(endpoint: string): Promise<void> {
    await this.api.delete(`/push/subscription?endpoint=${encodeURIComponent(endpoint)}`)
  }
}
