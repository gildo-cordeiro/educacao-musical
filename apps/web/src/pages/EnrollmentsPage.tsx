import { useCallback, useEffect, useMemo, useState } from 'react'
import { Link } from 'react-router'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { EnrollmentFormModal } from './EnrollmentFormModal'
import { EnrollmentsGateway, filterEnrollments, scheduleOf, teachersOf, type Enrollment, type SaveEnrollment } from './enrollmentsGateway'

export function EnrollmentsPage() {
  const { api, profile, activeRole } = useAuth()
  const gateway = useMemo(() => new EnrollmentsGateway(api), [api])
  const [enrollments, setEnrollments] = useState<Enrollment[] | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [teacherId, setTeacherId] = useState<number | null>(null)
  const [showEnded, setShowEnded] = useState(false)
  const [creating, setCreating] = useState(false)

  const load = useCallback(async () => {
    setError(null)
    try {
      setEnrollments(await gateway.list())
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : 'Não foi possível carregar as matrículas.')
    }
  }, [gateway])

  useEffect(() => {
    if (profile) void load()
  }, [profile, load])

  async function create(enrollment: SaveEnrollment) {
    try {
      await gateway.create(enrollment)
    } catch (failure) {
      return failure instanceof ApiError ? failure.message : 'Não foi possível salvar a matrícula.'
    }
    setCreating(false)
    await load()
    return null
  }

  const teachers = useMemo(() => teachersOf(enrollments ?? []), [enrollments])
  const visible = useMemo(() => filterEnrollments(enrollments ?? [], teacherId, showEnded), [enrollments, teacherId, showEnded])

  return (
    <main className="flex flex-col gap-6 px-5 md:px-0">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <h1 className="m-0 font-display text-4xl font-medium tracking-tight md:text-5xl">Matrículas</h1>
        {activeRole === 'owner' && (
          <button
            className="min-h-11 rounded-xl border-[1.5px] border-ink bg-accent px-5 text-[15px] font-semibold"
            onClick={() => setCreating(true)}
          >
            Nova matrícula
          </button>
        )}
      </div>
      {error && (
        <p role="alert" className="text-danger">
          {error}
        </p>
      )}
      {!error && enrollments === null && <p className="text-muted">Carregando...</p>}
      {enrollments && (
        <>
          <div className="flex flex-wrap items-center gap-4">
            {activeRole === 'owner' && (
              <label className="flex flex-col">
                <span className="sr-only">Professor</span>
                <select
                  className="min-h-11 rounded-xl border-[1.5px] border-ink bg-surface px-3 text-[15px]"
                  value={teacherId ?? ''}
                  onChange={(event) => setTeacherId(event.target.value === '' ? null : Number(event.target.value))}
                >
                  <option value="">Todos os professores</option>
                  {teachers.map((teacher) => (
                    <option key={teacher.id} value={teacher.id}>
                      {teacher.name}
                    </option>
                  ))}
                </select>
              </label>
            )}
            <label className="flex min-h-11 items-center gap-2 text-[15px]">
              <input type="checkbox" className="size-5 accent-ink" checked={showEnded} onChange={(event) => setShowEnded(event.target.checked)} />
              Mostrar encerradas
            </label>
          </div>
          {enrollments.length === 0 && <p className="text-muted">Nenhuma matrícula cadastrada.</p>}
          {enrollments.length > 0 && visible.length === 0 && <p className="text-muted">Nenhuma matrícula com esse filtro.</p>}
          {visible.length > 0 && (
            <div className="overflow-hidden rounded-2xl border-[1.5px] border-ink bg-surface">
              <div className="hidden grid-cols-[minmax(0,2fr)_minmax(0,1.3fr)_minmax(0,1.5fr)_minmax(0,1.7fr)_100px] gap-4 px-6 py-3.5 text-xs font-semibold tracking-wider text-muted uppercase md:grid">
                <span>Aluno e instrumento</span>
                <span>Plano</span>
                <span>Professor</span>
                <span>Horários</span>
                <span>Situação</span>
              </div>
              <ul className="m-0 list-none p-0">
                {visible.map((enrollment) => (
                  <li key={enrollment.id} className="border-t border-ink/15 first:border-t-0 md:first:border-t">
                    <Link
                      to={`/alunos/${enrollment.studentId}`}
                      className="flex min-h-14 flex-col gap-1 px-4 py-3 md:grid md:grid-cols-[minmax(0,2fr)_minmax(0,1.3fr)_minmax(0,1.5fr)_minmax(0,1.7fr)_100px] md:items-center md:gap-4 md:px-6"
                    >
                      <span>
                        <span className="block text-base font-semibold">{enrollment.studentName}</span>
                        <span className="block text-sm text-muted">{enrollment.instrumentName}</span>
                      </span>
                      <span>{enrollment.planName}</span>
                      <span>{enrollment.teacherName}</span>
                      <span className="text-muted">{scheduleOf(enrollment)}</span>
                      <span>
                        <span
                          className={`inline-block rounded-full px-3 py-1 text-[13px] font-semibold ${
                            enrollment.status === 'active' ? 'bg-success-soft text-success' : 'bg-neutral-soft text-muted'
                          }`}
                        >
                          {enrollment.status === 'active' ? 'Ativa' : 'Encerrada'}
                        </span>
                      </span>
                    </Link>
                  </li>
                ))}
              </ul>
            </div>
          )}
        </>
      )}
      {creating && <EnrollmentFormModal onSubmit={create} onClose={() => setCreating(false)} />}
    </main>
  )
}
