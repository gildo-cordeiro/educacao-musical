import { useCallback, useEffect, useMemo, useState } from 'react'
import { ClipboardList, Plus } from 'lucide-react'
import { Link, useSearchParams } from 'react-router'
import { EmptyState } from '../components/EmptyState'
import { ListSkeleton } from '../components/LoadingSkeletons'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { Badge } from '../components/ui/badge'
import { Button } from '../components/ui/button'
import { listBox, listItems, listRow } from '../lib/utils'
import { Checkbox } from '../components/ui/checkbox'
import { Label } from '../components/ui/label'
import { NativeSelect } from '../components/ui/native-select'
import { EnrollmentFormModal } from './EnrollmentFormModal'
import { EnrollmentsGateway, filterEnrollments, scheduleOf, teachersOf, type Enrollment, type SaveEnrollment } from './enrollmentsGateway'

export function EnrollmentsPage() {
  const { api, profile, activeRole, can } = useAuth()
  const gateway = useMemo(() => new EnrollmentsGateway(api), [api])
  const [enrollments, setEnrollments] = useState<Enrollment[] | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [teacherId, setTeacherId] = useState<number | null>(null)
  const [showEnded, setShowEnded] = useState(false)
  const [params, setParams] = useSearchParams()
  const isOwner = activeRole === 'owner'
  const canCreate = can('enrollments_manage')
  const [creating, setCreating] = useState(canCreate && params.has('novo'))
  const slotId = Number(params.get('novo'))
  const slotPrefill = slotId > 0 ? { slotId, teacherId: Number(params.get('professor')) || null } : undefined

  function closeForm() {
    setCreating(false)
    if (params.has('novo')) setParams({}, { replace: true })
  }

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
    closeForm()
    await load()
    return null
  }

  const teachers = useMemo(() => teachersOf(enrollments ?? []), [enrollments])
  const visible = useMemo(() => filterEnrollments(enrollments ?? [], teacherId, showEnded), [enrollments, teacherId, showEnded])

  return (
    <main className="flex flex-col gap-6 px-5 md:px-0">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <h1 className="m-0 font-display text-4xl font-medium tracking-tight md:text-5xl">Matrículas</h1>
        {canCreate && (
          <Button
            className="fixed right-5 bottom-24 z-10 h-13 gap-2 rounded-2xl px-5 md:static md:h-11 md:rounded-xl md:px-4"
            onClick={() => setCreating(true)}
          >
            <Plus size={20} strokeWidth={1.8} aria-hidden="true" className="md:hidden" />
            Nova matrícula
          </Button>
        )}
      </div>
      {error && (
        <p role="alert" className="text-danger">
          {error}
        </p>
      )}
      {!error && enrollments === null && <ListSkeleton />}
      {enrollments && (
        <>
          <div className="flex flex-wrap items-center gap-4">
            {isOwner && (
              <div className="w-64">
                <NativeSelect
                  aria-label="Professor"
                  value={teacherId ?? ''}
                  onChange={(event) => setTeacherId(event.target.value === '' ? null : Number(event.target.value))}
                >
                  <option value="">Todos os professores</option>
                  {teachers.map((teacher) => (
                    <option key={teacher.id} value={teacher.id}>
                      {teacher.name}
                    </option>
                  ))}
                </NativeSelect>
              </div>
            )}
            <Label className="min-h-11 flex-row items-center gap-2 text-[15px] font-normal">
              <Checkbox checked={showEnded} onCheckedChange={(checked) => setShowEnded(checked === true)} />
              Mostrar encerradas
            </Label>
          </div>
          {enrollments.length === 0 && (
            <EmptyState
              icon={ClipboardList}
              title="Nenhuma matrícula cadastrada"
              hint={canCreate ? 'Matricule o primeiro aluno para ele aparecer na agenda e nas mensalidades.' : 'As matrículas dos seus alunos aparecem aqui.'}
              action={canCreate ? { label: 'Nova matrícula', onClick: () => setCreating(true) } : undefined}
            />
          )}
          {enrollments.length > 0 && visible.length === 0 && (
            <EmptyState
              icon={ClipboardList}
              title="Nenhuma matrícula com esse filtro"
              hint="Mude o professor ou mostre as encerradas."
              action={{ label: 'Limpar filtro', secondary: true, onClick: () => { setTeacherId(null); setShowEnded(false) } }}
            />
          )}
          {visible.length > 0 && (
            <div className={listBox}>
              <div className="hidden grid-cols-[minmax(0,2fr)_minmax(0,1.3fr)_minmax(0,1.5fr)_minmax(0,1.7fr)_100px] gap-4 px-6 py-3.5 text-xs font-semibold tracking-wider text-muted-foreground uppercase md:grid">
                <span>Aluno e instrumento</span>
                <span>Plano</span>
                <span>Professor</span>
                <span>Horários</span>
                <span>Situação</span>
              </div>
              <ul className={listItems}>
                {visible.map((enrollment) => (
                  <li key={enrollment.id} className={listRow}>
                    <Link
                      to={`/alunos/${enrollment.studentId}`}
                      className="grid min-h-14 grid-cols-[minmax(0,1fr)_auto] gap-x-2 gap-y-1.5 p-3.5 md:grid-cols-[minmax(0,2fr)_minmax(0,1.3fr)_minmax(0,1.5fr)_minmax(0,1.7fr)_100px] md:items-center md:gap-4 md:px-6 md:py-3"
                    >
                      <span className="min-w-0">
                        <span className="text-base font-semibold md:block">{enrollment.studentName}</span>
                        <span className="text-base font-semibold before:content-['_·_'] md:block md:text-sm md:font-normal md:text-muted-foreground md:before:content-none">
                          {enrollment.instrumentName}
                        </span>
                      </span>
                      <span className="col-span-2 row-start-2 text-[13px] text-muted-foreground md:col-span-1 md:row-start-auto md:text-base md:text-foreground">
                        {enrollment.planName}
                        <span className="md:hidden"> com {enrollment.teacherName}</span>
                      </span>
                      <span className="hidden md:inline">{enrollment.teacherName}</span>
                      <span className="col-span-2 row-start-3 text-[13px] md:col-span-1 md:row-start-auto md:text-base md:text-muted-foreground">{scheduleOf(enrollment)}</span>
                      <span className="col-start-2 row-start-1 md:col-start-auto md:row-start-auto">
                        <Badge variant={enrollment.status === 'active' ? 'success' : 'neutral'}>
                          {enrollment.status === 'active' ? 'Ativa' : 'Encerrada'}
                        </Badge>
                      </span>
                    </Link>
                  </li>
                ))}
              </ul>
            </div>
          )}
        </>
      )}
      {creating && canCreate && <EnrollmentFormModal slotPrefill={slotPrefill} onSubmit={create} onClose={closeForm} />}
    </main>
  )
}
