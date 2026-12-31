import { stackedField } from '@/lib/utils'
import { useState, type FormEvent } from 'react'
import { Modal } from '../components/Modal'
import { Button } from '../components/ui/button'
import { Input } from '../components/ui/input'
import { Label } from '../components/ui/label'
import { NativeSelect } from '../components/ui/native-select'
import { endTime, longDate, timeText, type Lesson } from '../lib/lessons'
import type { MoveRequest } from './lessonsGateway'

interface MoveLessonModalProps {
  lesson: Lesson
  rooms: { id: number; name: string }[]
  onSubmit: (request: MoveRequest) => Promise<string | null>
  onClose: () => void
}

export function MoveLessonModal({ lesson, rooms, onSubmit, onClose }: MoveLessonModalProps) {
  const [date, setDate] = useState(lesson.date)
  const [startTime, setStartTime] = useState(timeText(lesson.startTime))
  const [roomId, setRoomId] = useState(String(lesson.roomId))
  const [error, setError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)
  const unchanged = date === lesson.date && startTime === timeText(lesson.startTime) && Number(roomId) === lesson.roomId

  async function submit(event: FormEvent) {
    event.preventDefault()
    if (date === '' || startTime === '') {
      setError('Informe a nova data e a hora.')
      return
    }
    setSaving(true)
    setError(null)
    const failure = await onSubmit({ date, startTime, roomId: Number(roomId) })
    setSaving(false)
    if (failure) setError(failure)
  }

  return (
    <Modal
      title="Mover só esta aula"
      subtitle={`${lesson.attendance.map((row) => row.studentName).join(', ')} · ${longDate(lesson.date)}, ${timeText(lesson.startTime)} às ${endTime(timeText(lesson.startTime), lesson.durationMin)}`}
      onClose={onClose}
    >
      <form onSubmit={submit} className="flex flex-col gap-4">
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
          <Label className={stackedField}>
            Nova data *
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
        <p className="m-0 text-[13px] text-muted-foreground">
          Professor: {lesson.teacherName}. A aula continua com {lesson.durationMin} minutos e os mesmos alunos.
        </p>
        <div className="rounded-xl border border-line bg-background p-3 text-[13px] text-muted-foreground">
          Só esta aula muda. O horário fixo de todas as semanas continua igual.
        </div>
        {error && (
          <p role="alert" className="m-0 rounded-xl bg-danger-soft px-3 py-2 text-[13px] text-danger-ink">
            {error}
          </p>
        )}
        <div className="flex justify-end gap-3">
          <Button type="button" variant="ghost" onClick={onClose}>
            Cancelar
          </Button>
          <Button type="submit" disabled={saving || unchanged}>
            Mover aula
          </Button>
        </div>
      </form>
    </Modal>
  )
}
