import { GraduationCap, Plus } from 'lucide-react'
import { useCallback, useEffect, useMemo, useState } from 'react'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { EmptyState } from '../components/EmptyState'
import { ListSkeleton } from '../components/LoadingSkeletons'
import { Badge } from '../components/ui/badge'
import { Button } from '../components/ui/button'
import type { InstrumentOption } from '../lib/enrollmentForm'
import { formatPhone } from '../lib/formatters'
import { listBox, listItems, listRow } from '../lib/utils'
import { CatalogGateway } from './catalogGateway'
import { TeacherFormModal } from './TeacherFormModal'
import { instrumentsText, TeachersGateway, type SaveTeacher, type Teacher } from './teachersGateway'

const COLUMNS = 'md:grid-cols-[minmax(0,1.6fr)_150px_minmax(0,1.6fr)_90px_130px_100px]'
const LIMITED_COLUMNS = 'md:grid-cols-[minmax(0,1.6fr)_150px_minmax(0,1.6fr)_130px_100px]'

export function TeachersPage() {
  const { api, profile, activeRole } = useAuth()
  const isOwner = activeRole === 'owner'
  const columns = isOwner ? COLUMNS : LIMITED_COLUMNS
  const gateway = useMemo(() => new TeachersGateway(api), [api])
  const catalog = useMemo(() => new CatalogGateway(api), [api])
  const [teachers, setTeachers] = useState<Teacher[] | null>(null)
  const [instruments, setInstruments] = useState<InstrumentOption[]>([])
  const [error, setError] = useState<string | null>(null)
  const [editing, setEditing] = useState<Teacher | 'new' | null>(null)

  const load = useCallback(async () => {
    setError(null)
    try {
      const [list, options] = await Promise.all([gateway.list(), catalog.instruments()])
      setTeachers(list)
      setInstruments(options)
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : 'Não foi possível carregar os professores.')
    }
  }, [gateway, catalog])

  useEffect(() => {
    if (profile) void load()
  }, [profile, load])

  async function save(teacher: SaveTeacher) {
    try {
      await gateway.save(editing === 'new' || editing === null ? null : editing.id, teacher)
    } catch (failure) {
      return failure instanceof ApiError ? failure.message : 'Não foi possível salvar o professor.'
    }
    setEditing(null)
    await load()
    return null
  }

  async function remove(teacher: Teacher) {
    try {
      await gateway.remove(teacher.id)
    } catch (failure) {
      return failure instanceof ApiError ? failure.message : 'Não foi possível excluir o professor.'
    }
    setEditing(null)
    await load()
    return null
  }

  async function invite(teacher: Teacher, email: string) {
    return (await gateway.invite(teacher.id, email)).code
  }

  return (
    <main className="flex flex-col gap-6 px-5 md:px-0">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <h1 className="m-0 font-display text-4xl font-medium tracking-tight md:text-5xl">Professores</h1>
        <Button
          className="fixed right-5 bottom-24 z-10 h-13 gap-2 rounded-2xl px-5 md:static md:h-11 md:rounded-xl md:px-4"
          onClick={() => setEditing('new')}
        >
          <Plus size={20} strokeWidth={1.8} aria-hidden="true" className="md:hidden" />
          Novo professor
        </Button>
      </div>
      {error && (
        <p role="alert" className="text-danger">
          {error}
        </p>
      )}
      {!error && teachers === null && <ListSkeleton />}
      {teachers?.length === 0 && (
        <EmptyState
          icon={GraduationCap}
          title="Nenhum professor cadastrado"
          hint="Cadastre o primeiro professor para montar horários e matrículas."
          action={{ label: 'Novo professor', onClick: () => setEditing('new') }}
        />
      )}
      {teachers && teachers.length > 0 && (
        <div className={listBox}>
          <div className={`hidden gap-4 px-6 py-3.5 text-xs font-semibold tracking-wider text-muted-foreground uppercase md:grid ${columns}`}>
            <span>Professor</span>
            <span>Celular</span>
            <span>Instrumentos</span>
            {isOwner && <span>Repasse</span>}
            <span>Login no app</span>
            <span>Situação</span>
          </div>
          <ul className={listItems}>
            {teachers.map((teacher) => (
              <li key={teacher.id} className={listRow}>
                <button
                  type="button"
                  onClick={() => setEditing(teacher)}
                  className={`grid w-full min-h-14 cursor-pointer grid-cols-[minmax(0,1fr)_auto] gap-x-2 gap-y-1.5 p-3.5 text-left md:items-center md:gap-4 md:px-6 md:py-3 ${columns}`}
                >
                  <span className="min-w-0 text-base font-semibold">{teacher.name}</span>
                  <span className="col-start-2 row-start-1 md:col-start-auto md:row-start-auto md:order-last">
                    <Badge variant={teacher.active ? 'success' : 'neutral'}>{teacher.active ? 'Ativo' : 'Inativo'}</Badge>
                  </span>
                  <span className="hidden md:inline">{teacher.phone ? formatPhone(teacher.phone) : '—'}</span>
                  <span className="col-span-2 row-start-2 text-[13px] text-muted-foreground md:col-span-1 md:row-start-auto md:text-base md:text-foreground">
                    {instrumentsText(teacher) || 'Sem instrumentos'}
                    {isOwner && <span className="md:hidden"> · repasse {teacher.payoutPercentage}%</span>}
                  </span>
                  {isOwner && <span className="hidden md:inline">{teacher.payoutPercentage}%</span>}
                  <span className="col-span-2 row-start-3 md:col-span-1 md:row-start-auto">
                    <Badge variant={teacher.hasLogin ? 'success' : 'neutral'}>{teacher.hasLogin ? 'Com login' : 'Sem login'}</Badge>
                  </span>
                </button>
              </li>
            ))}
          </ul>
        </div>
      )}
      {editing && (
        <TeacherFormModal
          teacher={editing === 'new' ? null : editing}
          instruments={instruments}
          onSubmit={save}
          onInvite={invite}
          onDelete={remove}
          onClose={() => setEditing(null)}
          limited={!isOwner}
        />
      )}
    </main>
  )
}
