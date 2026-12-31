import { Plus, Users } from 'lucide-react'
import { useCallback, useEffect, useMemo, useState } from 'react'
import { Link } from 'react-router'
import { EmptyState } from '../components/EmptyState'
import { ListSkeleton } from '../components/LoadingSkeletons'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { formatPhone } from '../lib/formatters'
import { StudentFormModal } from './StudentFormModal'
import { filterStudents, StudentsGateway, type SaveStudent, type Student } from './studentsGateway'
import { Button } from '../components/ui/button'
import { listBox, listItems, listRow } from '../lib/utils'
import { Checkbox } from '../components/ui/checkbox'
import { Input } from '../components/ui/input'
import { Label } from '../components/ui/label'

export function StudentsPage() {
  const { api, profile, can } = useAuth()
  const gateway = useMemo(() => new StudentsGateway(api), [api])
  const [students, setStudents] = useState<Student[] | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [search, setSearch] = useState('')
  const [showInactive, setShowInactive] = useState(false)
  const [creating, setCreating] = useState(false)
  const canCreate = can('students_manage')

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
        {canCreate && (
          <Button
            className="fixed right-5 bottom-24 z-10 h-13 gap-2 rounded-2xl px-5 md:static md:h-11 md:rounded-xl md:px-4"
            onClick={() => setCreating(true)}
          >
            <Plus size={20} strokeWidth={1.8} aria-hidden="true" className="md:hidden" />
            Novo aluno
          </Button>
        )}
      </div>
      {error && (
        <p role="alert" className="text-danger">
          {error}
        </p>
      )}
      {!error && students === null && <ListSkeleton />}
      {students && (
        <>
          <div className="flex flex-wrap items-center gap-4">
            <Input
              type="search"
              aria-label="Buscar aluno"
              className="max-w-md flex-1 basis-60"
              value={search}
              onChange={(event) => setSearch(event.target.value)}
              placeholder="Buscar aluno"
            />
            <Label className="min-h-11 flex-row items-center gap-2 text-[15px] font-normal">
              <Checkbox checked={showInactive} onCheckedChange={(checked) => setShowInactive(checked === true)} />
              Mostrar inativos
            </Label>
          </div>
          {students.length === 0 && (
          <EmptyState
            icon={Users}
            title="Nenhum aluno cadastrado"
            hint={canCreate ? 'Cadastre o primeiro aluno para matriculá-lo.' : 'Os alunos das suas matrículas aparecem aqui.'}
            action={canCreate ? { label: 'Novo aluno', onClick: () => setCreating(true) } : undefined}
          />
        )}
          {students.length > 0 && visible.length === 0 && (
          <EmptyState
            icon={Users}
            title="Nenhum aluno encontrado"
            hint="Confira o nome ou mostre os inativos."
            action={{ label: 'Limpar busca', secondary: true, onClick: () => { setSearch(''); setShowInactive(false) } }}
          />
        )}
          {visible.length > 0 && (
            <div className={listBox}>
              <div className="hidden grid-cols-[minmax(0,2fr)_150px_minmax(0,2fr)_110px] gap-4 px-6 py-3.5 text-xs font-semibold tracking-wider text-muted-foreground uppercase md:grid">
                <span>Aluno</span>
                <span>Telefone</span>
                <span>Responsável</span>
                <span>Situação</span>
              </div>
              <ul className={listItems}>
                {visible.map((student) => (
                  <li key={student.id} className={listRow}>
                    <Link
                      to={`/alunos/${student.id}`}
                      className="grid min-h-14 grid-cols-[minmax(0,1fr)_auto] items-center gap-x-2 gap-y-1 p-3 md:grid-cols-[minmax(0,2fr)_150px_minmax(0,2fr)_110px] md:gap-4 md:px-6"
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
                      <span className="col-span-2 row-start-2 text-[13px] text-muted-foreground md:col-span-1 md:row-start-auto md:text-base md:text-foreground">{student.phone ? formatPhone(student.phone) : '—'}</span>
                      <span className={`col-span-2 row-start-3 text-[13px] text-muted-foreground md:col-span-1 md:row-start-auto md:text-base ${student.guardian ? '' : 'hidden md:inline'}`}>{student.guardian ? `Resp.: ${student.guardian.name}` : '—'}</span>
                      <span className="col-start-2 row-start-1 md:col-start-auto md:row-start-auto">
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
      {creating && canCreate && <StudentFormModal student={null} withCpf={can('guardian_cpf_view')} onSubmit={create} onClose={() => setCreating(false)} />}
    </main>
  )
}
