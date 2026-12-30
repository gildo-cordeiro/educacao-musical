import { useCallback, useEffect, useMemo, useState } from 'react'
import { Link } from 'react-router'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { formatPhone } from '../lib/formatters'
import { StudentFormModal } from './StudentFormModal'
import { filterStudents, StudentsGateway, type SaveStudent, type Student } from './studentsGateway'

export function StudentsPage() {
  const { api, profile, activeRole } = useAuth()
  const gateway = useMemo(() => new StudentsGateway(api), [api])
  const [students, setStudents] = useState<Student[] | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [search, setSearch] = useState('')
  const [showInactive, setShowInactive] = useState(false)
  const [creating, setCreating] = useState(false)
  const isOwner = activeRole === 'owner'

  const load = useCallback(async () => {
    setError(null)
    try {
      setStudents(await gateway.list())
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : 'Não foi possível carregar os alunos.')
    }
  }, [gateway])

  useEffect(() => {
    if (profile) void load()
  }, [profile, load])

  async function create(student: SaveStudent) {
    try {
      await gateway.create(student)
    } catch (failure) {
      return failure instanceof ApiError ? failure.message : 'Não foi possível salvar o aluno.'
    }
    setCreating(false)
    await load()
    return null
  }

  const visible = useMemo(() => filterStudents(students ?? [], search, showInactive), [students, search, showInactive])

  return (
    <main className="flex flex-col gap-6 px-5 md:px-0">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <h1 className="m-0 font-display text-4xl font-medium tracking-tight md:text-5xl">Alunos</h1>
        {isOwner && (
          <button
            className="min-h-11 rounded-xl border-[1.5px] border-ink bg-primary px-5 text-[15px] font-semibold"
            onClick={() => setCreating(true)}
          >
            Novo aluno
          </button>
        )}
      </div>
      {error && (
        <p role="alert" className="text-danger">
          {error}
        </p>
      )}
      {!error && students === null && <p className="text-muted-foreground">Carregando...</p>}
      {students && (
        <>
          <div className="flex flex-wrap items-center gap-4">
            <label className="flex min-h-11 max-w-md flex-1 basis-60 items-center rounded-xl border-[1.5px] border-ink bg-surface px-3.5">
              <span className="sr-only">Buscar aluno</span>
              <input
                type="search"
                value={search}
                onChange={(event) => setSearch(event.target.value)}
                placeholder="Buscar aluno"
                className="min-w-0 flex-1 bg-transparent text-[15px] outline-none"
              />
            </label>
            <label className="flex min-h-11 items-center gap-2 text-[15px]">
              <input
                type="checkbox"
                className="size-5 accent-ink"
                checked={showInactive}
                onChange={(event) => setShowInactive(event.target.checked)}
              />
              Mostrar inativos
            </label>
          </div>
          {students.length === 0 && <p className="text-muted-foreground">Nenhum aluno cadastrado.</p>}
          {students.length > 0 && visible.length === 0 && <p className="text-muted-foreground">Nenhum aluno encontrado.</p>}
          {visible.length > 0 && (
            <div className="overflow-hidden rounded-2xl border-[1.5px] border-ink bg-surface">
              <div className="hidden grid-cols-[minmax(0,2fr)_150px_minmax(0,2fr)_110px] gap-4 px-6 py-3.5 text-xs font-semibold tracking-wider text-muted-foreground uppercase md:grid">
                <span>Aluno</span>
                <span>Telefone</span>
                <span>Responsável</span>
                <span>Situação</span>
              </div>
              <ul className="m-0 list-none p-0">
                {visible.map((student) => (
                  <li key={student.id} className="border-t border-ink/15 first:border-t-0 md:first:border-t">
                    <Link
                      to={`/alunos/${student.id}`}
                      className="flex min-h-14 flex-col gap-1 px-4 py-3 md:grid md:grid-cols-[minmax(0,2fr)_150px_minmax(0,2fr)_110px] md:items-center md:gap-4 md:px-6"
                    >
                      <span className="flex items-center gap-3">
                        <span
                          aria-hidden="true"
                          className="flex size-10 shrink-0 items-center justify-center rounded-full bg-ink font-display text-lg text-background"
                        >
                          {student.name.charAt(0).toUpperCase()}
                        </span>
                        <span className="text-base font-semibold">{student.name}</span>
                      </span>
                      <span>{student.phone ? formatPhone(student.phone) : '—'}</span>
                      <span className="text-muted-foreground">{student.guardian ? `Resp.: ${student.guardian.name}` : '—'}</span>
                      <span>
                        <span
                          className={`inline-block rounded-full px-3 py-1 text-[13px] font-semibold ${
                            student.active ? 'bg-success-soft text-success' : 'bg-neutral-soft text-muted-foreground'
                          }`}
                        >
                          {student.active ? 'Ativo' : 'Inativo'}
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
      {creating && <StudentFormModal student={null} onSubmit={create} onClose={() => setCreating(false)} />}
    </main>
  )
}
