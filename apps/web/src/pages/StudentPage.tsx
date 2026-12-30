import { useCallback, useEffect, useMemo, useState } from 'react'
import { Link, useNavigate, useParams } from 'react-router'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { Modal } from '../components/Modal'
import { ageFrom, formatCpf, formatPhone } from '../lib/formatters'
import { formatDate } from '../lib/money'
import { todayIso } from '../lib/months'
import { EnrollmentsGateway, scheduleOf, type Enrollment } from './enrollmentsGateway'
import { StudentFormModal } from './StudentFormModal'
import { StudentsGateway, type SaveStudent, type Student } from './studentsGateway'

function Field({ label, value }: { label: string; value: string | null }) {
  return (
    <div>
      <div className="text-[15px]">{value || '—'}</div>
      <div className="text-[13px] text-muted-foreground">{label}</div>
    </div>
  )
}

export function StudentPage() {
  const { id } = useParams()
  const studentId = Number(id)
  const navigate = useNavigate()
  const { api, profile, activeRole } = useAuth()
  const gateway = useMemo(() => new StudentsGateway(api), [api])
  const [student, setStudent] = useState<Student | null>(null)
  const [enrollments, setEnrollments] = useState<Enrollment[]>([])
  const [error, setError] = useState<string | null>(null)
  const [editing, setEditing] = useState(false)
  const [deleting, setDeleting] = useState(false)
  const [deleteError, setDeleteError] = useState<string | null>(null)
  const isOwner = activeRole === 'owner'

  const load = useCallback(async () => {
    setError(null)
    try {
      setStudent(await gateway.get(studentId))
      setEnrollments(await new EnrollmentsGateway(api).list(studentId))
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : 'Não foi possível carregar o aluno.')
    }
  }, [api, gateway, studentId])

  useEffect(() => {
    if (profile) void load()
  }, [profile, load])

  async function save(values: SaveStudent) {
    try {
      await gateway.update(studentId, values)
    } catch (failure) {
      return failure instanceof ApiError ? failure.message : 'Não foi possível salvar o aluno.'
    }
    setEditing(false)
    await load()
    return null
  }

  async function remove() {
    try {
      await gateway.remove(studentId)
    } catch (failure) {
      setDeleteError(failure instanceof ApiError ? failure.message : 'Não foi possível excluir o aluno.')
      return
    }
    void navigate('/alunos', { replace: true })
  }

  const age = student?.birthDate ? ageFrom(student.birthDate, todayIso()) : null

  return (
    <main className="flex max-w-3xl flex-col gap-5 px-5 md:px-0">
      <Link to="/alunos" className="text-sm text-muted-foreground underline">
        Alunos
      </Link>
      {error && (
        <p role="alert" className="text-danger">
          {error}
        </p>
      )}
      {!error && !student && <p className="text-muted-foreground">Carregando...</p>}
      {student && (
        <>
          <div className="flex flex-wrap items-center gap-4">
            <div
              aria-hidden="true"
              className="flex size-14 items-center justify-center rounded-full bg-ink font-display text-2xl text-background"
            >
              {student.name.charAt(0).toUpperCase()}
            </div>
            <div className="min-w-0 flex-1 basis-60">
              <h1 className="m-0 font-display text-3xl font-medium tracking-tight md:text-4xl">{student.name}</h1>
              <div className="flex flex-wrap items-center gap-2 text-sm text-muted-foreground">
                <span
                  className={`inline-block rounded-full px-3 py-1 text-[13px] font-semibold ${
                    student.active ? 'bg-success-soft text-success' : 'bg-neutral-soft text-muted-foreground'
                  }`}
                >
                  {student.active ? 'Ativo' : 'Inativo'}
                </span>
                {age !== null && (
                  <span>
                    {age} {age === 1 ? 'ano' : 'anos'}
                    {age < 18 && student.guardian ? ' · menor de idade, com responsável' : age < 18 ? ' · menor de idade' : ''}
                  </span>
                )}
              </div>
            </div>
            {isOwner && (
              <button
                className="min-h-11 rounded-xl border-[1.5px] border-ink bg-primary px-5 text-[15px] font-semibold"
                onClick={() => setEditing(true)}
              >
                Editar aluno
              </button>
            )}
          </div>
          <section className="flex flex-col gap-3 rounded-2xl border-[1.5px] border-ink bg-surface p-5">
            <h2 className="m-0 font-display text-xl font-medium">Contato</h2>
            <Field label="Telefone do aluno" value={student.phone ? formatPhone(student.phone) : null} />
            <Field label="Instagram" value={student.instagram} />
          </section>
          {student.guardian && (
            <section className="flex flex-col gap-3 rounded-2xl border-[1.5px] border-ink bg-surface p-5">
              <h2 className="m-0 font-display text-xl font-medium">Responsável</h2>
              <Field label="Nome" value={student.guardian.name} />
              <Field label="Telefone do responsável" value={student.guardian.phone ? formatPhone(student.guardian.phone) : null} />
              {isOwner && <Field label="CPF" value={student.guardian.cpf ? formatCpf(student.guardian.cpf) : null} />}
            </section>
          )}
          <section className="flex flex-col gap-2 rounded-2xl border-[1.5px] border-ink bg-surface p-5">
            <h2 className="m-0 font-display text-xl font-medium">Necessidades específicas</h2>
            <p className="m-0">{student.specialNeeds || '—'}</p>
            <p className="m-0 text-[13px] text-muted-foreground">Visível só para o administrador e os professores do aluno</p>
          </section>
          <section className="flex flex-col gap-3 rounded-2xl border-[1.5px] border-ink bg-surface p-5">
            <h2 className="m-0 font-display text-xl font-medium">Matrículas</h2>
            {enrollments.length === 0 && <p className="m-0 text-muted-foreground">Nenhuma matrícula.</p>}
            {enrollments.map((enrollment) => (
              <div key={enrollment.id} className="flex flex-wrap items-start justify-between gap-2">
                <div>
                  <div className="font-semibold">
                    {enrollment.instrumentName} · {enrollment.planName}
                  </div>
                  <div className="text-sm text-muted-foreground">
                    Com {enrollment.teacherName} desde {formatDate(enrollment.startDate)} · {scheduleOf(enrollment)}
                  </div>
                </div>
                <span
                  className={`inline-block rounded-full px-3 py-1 text-[13px] font-semibold ${
                    enrollment.status === 'active' ? 'bg-success-soft text-success' : 'bg-neutral-soft text-muted-foreground'
                  }`}
                >
                  {enrollment.status === 'active' ? 'Ativa' : 'Encerrada'}
                </span>
              </div>
            ))}
          </section>
          {isOwner && (
            <button className="self-start text-danger underline" onClick={() => setDeleting(true)}>
              Excluir aluno
            </button>
          )}
        </>
      )}
      {editing && student && <StudentFormModal student={student} onSubmit={save} onClose={() => setEditing(false)} />}
      {deleting && student && (
        <Modal title="Excluir aluno" subtitle={student.name} onClose={() => setDeleting(false)}>
          <p className="m-0">Isso apaga o cadastro do aluno. Se ele tiver matrículas ou histórico, a exclusão é recusada.</p>
          {deleteError && (
            <p role="alert" className="mt-3 text-danger">
              {deleteError}
            </p>
          )}
          <div className="form-actions mt-4 flex justify-end gap-3">
            <button className="min-h-11 px-4 underline" onClick={() => setDeleting(false)}>
              Cancelar
            </button>
            <button className="min-h-11 rounded-xl border-[1.5px] border-ink bg-danger px-5 font-semibold text-surface" onClick={() => void remove()}>
              Excluir
            </button>
          </div>
        </Modal>
      )}
    </main>
  )
}
