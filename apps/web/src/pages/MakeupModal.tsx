import { stackedField } from '@/lib/utils'
import { useState, type FormEvent } from 'react'
import { Modal } from '../components/Modal'
import { Button } from '../components/ui/button'
import { Input } from '../components/ui/input'
import { Label } from '../components/ui/label'
import { NativeSelect } from '../components/ui/native-select'
import { dayMonth, timeText, type AttendanceRow, type Lesson } from '../lib/lessons'
import type { MakeupRequest } from './lessonsGateway'

interface MakeupModalProps {
  lesson: Lesson
  row: AttendanceRow
  rooms: { id: number; name: string }[]
  onSubmit: (makeup: MakeupRequest) => Promise<string | null>
  onClose: () => void
}

export function MakeupModal({ lesson, row, rooms, onSubmit, onClose }: MakeupModalProps) {
  const [date, setDate] = useState(row.makeup?.date ?? '')
  const [startTime, setStartTime] = useState(row.makeup ? timeText(row.makeup.startTime) : timeText(lesson.startTime))
  const [roomId, setRoomId] = useState(String(row.makeup?.roomId ?? lesson.roomId))
  const [error, setError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)

  async function submit(event: FormEvent) {
    event.preventDefault()
    if (date === '' || startTime === '' || roomId === '') {
      setError('Informe a data, a hora e a sala da reposição.')
      return
    }
    setSaving(true)
    const failure = await onSubmit({ studentId: row.studentId, date, startTime, roomId: Number(roomId) })
    setSaving(false)
    if (failure) setError(failure)
  }

  return (
    <Modal
      title={row.makeup ? 'Remarcar reposição' : 'Agendar reposição'}
      subtitle={`${row.studentName} · aula perdida de ${dayMonth(lesson.date)}`}
      onClose={onClose}
    >
      <form onSubmit={submit} className="flex flex-col gap-4">
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
          <Label className={stackedField}>
            Data *
            <Input type="date" value={date} onChange={(event) => setDate(event.target.value)} />
          </Label>
          <Label className={stackedField}>
            Início *
            <Input type="time" value={startTime} onChange={(event) => setStartTime(event.target.value)} />
          </Label>
        </div>
        <Label className={stackedField}>
          Sala *
          <NativeSelect value={roomId} onChange={(event) => setRoomId(event.target.value)}>
            {rooms.map((room) => (
              <option key={room.id} value={room.id}>
                {room.name}
              </option>
            ))}
          </NativeSelect>
        </Label>
        {error && (
          <p role="alert" className="text-danger">
            {error}
          </p>
        )}
        <div className="flex justify-end gap-3">
          <Button type="button" variant="ghost" onClick={onClose}>
            Cancelar
          </Button>
          <Button type="submit" disabled={saving}>
            Salvar
          </Button>
        </div>
      </form>
    </Modal>
  )
}
