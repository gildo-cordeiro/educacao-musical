import { describe, expect, it } from 'vitest'
import { fromBase64Url, toBase64Url } from './browserPush'

describe('base64url', () => {
  it('round-trips bytes without padding', () => {
    const bytes = new Uint8Array([251, 255, 190, 1, 2])
    const text = toBase64Url(bytes.buffer)
    expect(text).toBe('-_--AQI')
    expect(Array.from(fromBase64Url(text))).toEqual(Array.from(bytes))
  })

  it('reads the padded and unpadded forms alike', () => {
    expect(Array.from(fromBase64Url('AQI'))).toEqual([1, 2])
    expect(Array.from(fromBase64Url('AQI='))).toEqual([1, 2])
  })
})
