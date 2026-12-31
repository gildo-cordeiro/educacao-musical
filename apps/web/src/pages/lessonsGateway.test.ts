import { describe, expect, it, vi } from 'vitest'
import type { ApiClient } from '../api/apiClient'
import { LessonsGateway } from './lessonsGateway'

function client() {
  const api = { get: vi.fn(async () => ({ lessons: [], holidays: [] })), put: vi.fn(async () => ({})), post: vi.fn(async () => ({})), delete: vi.fn(async () => undefined) }
  return { api, gateway: new LessonsGateway(api as unknown as ApiClient) }
}

describe('LessonsGateway', () => {
  it('lists a period', async () => {
    const { api, gateway } = client()
    await gateway.list('2026-12-28', '2027-01-03')
    expect(api.get).toHaveBeenCalledWith('/lessons?from=2026-12-28&to=2027-01-03')
  })

  it('saves the record and the status of a lesson', async () => {
    const { api, gateway } = client()
    await gateway.saveRecord(5, 'Escalas', [{ studentId: 1, status: 'present', note: null }])
    expect(api.put).toHaveBeenCalledWith('/lessons/5/record', { report: 'Escalas', attendance: [{ studentId: 1, status: 'present', note: null }] })
    await gateway.setCancelled(5, true)
    expect(api.put).toHaveBeenCalledWith('/lessons/5/status', { cancelled: true })
  })

  it('schedules and removes a makeup', async () => {
    const { api, gateway } = client()
    await gateway.scheduleMakeup(5, { studentId: 1, date: '2027-01-05', startTime: '09:00', roomId: 2 })
    expect(api.post).toHaveBeenCalledWith('/lessons/5/makeup', { studentId: 1, date: '2027-01-05', startTime: '09:00', roomId: 2 })
    await gateway.unscheduleMakeup(5, 1)
    expect(api.delete).toHaveBeenCalledWith('/lessons/5/makeup/1')
  })

  it('moves a single lesson and undoes it', async () => {
    const { api, gateway } = client()
    await gateway.move(5, { date: '2027-01-06', startTime: '17:00', roomId: 2 })
    expect(api.post).toHaveBeenCalledWith('/lessons/5/move', { date: '2027-01-06', startTime: '17:00', roomId: 2 })
    await gateway.undoMove(5)
    expect(api.delete).toHaveBeenCalledWith('/lessons/5/move')
  })

  it('marks and unmarks a holiday', async () => {
    const { api, gateway } = client()
    await gateway.saveHoliday('2027-01-01', 'Confraternização Universal')
    expect(api.put).toHaveBeenCalledWith('/holidays/2027-01-01', { name: 'Confraternização Universal' })
    await gateway.deleteHoliday('2027-01-01')
    expect(api.delete).toHaveBeenCalledWith('/holidays/2027-01-01')
  })
})
