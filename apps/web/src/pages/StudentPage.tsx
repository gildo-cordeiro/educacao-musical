import { MessageCircle } from 'lucide-react'
import { useCallback, useEffect, useMemo, useState } from 'react'
import { Link, useNavigate, useParams } from 'react-router'
import { DetailSkeleton } from '../components/LoadingSkeletons'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { Modal } from '../components/Modal'
import { StudentHistory } from '../components/StudentHistory'
import { ageFrom, formatCpf, formatPhone } from '../lib/formatters'
import { formatDate } from '../lib/money'
import { todayIso } from '../lib/months'
import { whatsAppUrl } from '../lib/whatsapp'
import { EnrollmentFormModal } from './EnrollmentFormModal'
import { EnrollmentsGateway, scheduleOf, type Enrollment, type SaveEnrollment } from './enrollmentsGateway'
import { StudentFormModal } from './StudentFormModal'
import { StudentsGateway, type SaveStudent, type Student } from './studentsGateway'
import { Button } from '../components/ui/button'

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
  const { api, profile, activeRole, can } = useAuth()
  const gateway = useMemo(() => new StudentsGateway(api), [api])
  const [student, setStudent] = useState<Student | null>(null)
  const [enrollments, setEnrollments] = useState<Enrollment[]>([])
  const [error, setError] = useState<string | null>(null)
  const [editing, setEditing] = useState(false)
  const [editingEnrollment, setEditingEnrollment] = useState<Enrollment | null>(null)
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

  async function saveEnrollment(enrollment: Enrollment, values: SaveEnrollment) {
    try {
      await new EnrollmentsGateway(api).update(enrollment.id, values)
    } catch (failure) {
      return failure instanceof ApiError ? failure.message : 'Não foi possível salvar a matrícula.'
    }
    setEditingEnrollment(null)
    await load()
    return null
  }

  async function removeEnrollment(enrollment: Enrollment) {
    try {
      await new EnrollmentsGateway(api).remove(enrollment.id)
    } catch (failure) {
      return failure instanceof ApiError ? failure.message : 'Não foi possível excluir a matrícula.'
    }
    setEditingEnrollment(null)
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

  const whatsApp = student ? whatsAppUrl(student.phone || student.guardian?.phone || null) : null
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
      {!error && !student && <DetailSkeleton />}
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
            <div className="flex flex-wrap gap-2">
              {whatsApp && (
                <Button variant="secondary" asChild>
                  <a href={whatsApp} target="_blank" rel="noreferrer">
                    <MessageCircle aria-hidden="true" />
                    Abrir no WhatsApp
                  </a>
                </Button>
              )}
              {can('students_manage') && <Button onClick={() => setEditing(true)}>Editar aluno</Button>}
            </div>
          </div>
          <section className="flex flex-col gap-3 rounded-2xl border border-line shadow-card bg-surface p-5">
            <h2 className="m-0 font-display text-xl font-medium">Contato</h2>
            <Field label="Telefone do aluno" value={student.phone ? formatPhone(student.phone) : null} />
            <Field label="Instagram" value={student.instagram} />
          </section>
          {student.guardian && (
            <section className="flex flex-col gap-3 rounded-2xl border border-line shadow-card bg-surface p-5">
              <h2 className="m-0 font-display text-xl font-medium">Responsável</h2>
              <Field label="Nome" value={student.guardian.name} />
              <Field label="Telefone do responsável" value={student.guardian.phone ? formatPhone(student.guardian.phone) : null} />
              {can('guardian_cpf_view') && <Field label="CPF" value={student.guardian.cpf ? formatCpf(student.guardian.cpf) : null} />}
            </section>
          )}
          <section className="flex flex-col gap-2 rounded-2xl border border-line shadow-card bg-surface p-5">
            <h2 className="m-0 font-display text-xl font-medium">Necessidades específicas</h2>
            <p className="m-0">{student.specialNeeds || '—'}</p>
            <p className="m-0 text-[13px] text-muted-foreground">Visível só para o administrador e os professores do aluno</p>
          </section>
          <section className="flex flex-col gap-3 rounded-2xl border border-line shadow-card bg-surface p-5">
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
                <div className="flex items-center gap-2">
                  <span
                    className={`inline-block rounded-full px-3 py-1 text-[13px] font-semibold ${
                      enrollment.status === 'active' ? 'bg-success-soft text-success' : 'bg-neutral-soft text-muted-foreground'
                    }`}
                  >
                    {enrollment.status === 'active' ? 'Ativa' : 'Encerrada'}
                  </span>
                  {can('enrollments_manage') && (
                    <Button variant="secondary" aria-label={`Editar matrícula de ${enrollment.instrumentName}`} onClick={() => setEditingEnrollment(enrollment)}>
                      Editar
                    </Button>
                  )}
                </div>
              </div>
            ))}
          </section>
          <StudentHistory studentId={studentId} showInvoices={can('invoices_view')} canRemind={isOwner} />
          {can('students_delete') && (
            <Button variant="ghost" className="self-start px-0 text-danger hover:bg-transparent" onClick={() => setDeleting(true)}>
              Excluir aluno
            </Button>
          )}
        </>
      )}
      {editingEnrollment && (
        <EnrollmentFormModal
          enrollment={editingEnrollment}
          onSubmit={(values) => saveEnrollment(editingEnrollment, values)}
          onDelete={removeEnrollment}
          onClose={() => setEditingEnrollment(null)}
        />
      )}
      {editing && student && <StudentFormModal student={student} withCpf={can('guardian_cpf_view')} onSubmit={save} onClose={() => setEditing(false)} />}
      {deleting && student && (
        <Modal title="Excluir aluno" subtitle={student.name} onClose={() => setDeleting(false)}>
          <p className="m-0">Isso apaga o cadastro do aluno. Se ele tiver matrículas ou histórico, a exclusão é recusada.</p>
          {deleteError && (
            <p role="alert" className="mt-3 text-danger">
              {deleteError}
            </p>
          )}
          <div className="form-actions mt-4 flex justify-end gap-3">
            <Button variant="ghost" onClick={() => setDeleting(false)}>
              Cancelar
            </Button>
            <Button variant="destructive" onClick={() => void remove()}>
              Excluir
            </Button>
          </div>
        </Modal>
      )}
    </main>
  )
}
