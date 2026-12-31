import { Banknote, ClipboardList } from 'lucide-react'
import { useEffect, useMemo, useState } from 'react'
import { ApiError } from '../api/apiClient'
import { useAuth } from '../auth/AuthProvider'
import { formatDate, formatMoney } from '../lib/money'
import { lessonOutcome, lessonText } from '../lib/studentHistory'
import { listBox, listItems, listRow } from '../lib/utils'
import { InvoicesGateway, type Invoice } from '../pages/invoicesGateway'
import { StudentsGateway, type StudentLesson } from '../pages/studentsGateway'
import { EmptyState } from './EmptyState'
import { ListSkeleton } from './LoadingSkeletons'
import { ReminderLink } from './ReminderLink'
import { StatusPill } from './StatusPill'
import { Badge } from './ui/badge'
import { Tabs, TabsContent, TabsList, TabsTrigger } from './ui/tabs'

const TAB = 'data-[state=active]:bg-primary data-[state=active]:text-ink px-4'

function failureText(failure: unknown, fallback: string): string {
  return failure instanceof ApiError ? failure.message : fallback
}

function monthLabel(isoDate: string): string {
  const [year = '', month = ''] = isoDate.split('-')
  return `${month}/${year}`
}

function LessonRow({ lesson }: { lesson: StudentLesson }) {
  const outcome = lessonOutcome(lesson)
  const text = lessonText(lesson)
  return (
    <li className={`grid grid-cols-[minmax(0,1fr)_auto] items-start gap-x-3 gap-y-1 p-3.5 md:px-6 ${listRow}`}>
      <div className="min-w-0">
        <div className="text-base font-semibold">
          {formatDate(lesson.date)} · {lesson.startTime.slice(0, 5)}
        </div>
        <div className="text-[13px] text-muted-foreground">{lesson.teacherName}</div>
        {text && <p className="mt-1 mb-0 text-sm leading-snug">{text}</p>}
      </div>
      <Badge variant={outcome.variant}>{outcome.label}</Badge>
    </li>
  )
}

function InvoiceRow({ invoice, canRemind }: { invoice: Invoice; canRemind: boolean }) {
  return (
    <li className={`grid grid-cols-[minmax(0,1fr)_auto] items-center gap-x-3 gap-y-2 p-3.5 md:px-6 ${listRow}`}>
      <div className="min-w-0">
        <div className="text-base font-semibold">
          {monthLabel(invoice.referenceMonth)} · {invoice.instrumentName}
        </div>
        <div className="text-[13px] text-muted-foreground">
          {formatMoney(invoice.amount)} · vence {formatDate(invoice.dueDate)}
          {invoice.status === 'paid' && invoice.paidOn ? ` · paga em ${formatDate(invoice.paidOn)}` : ''}
        </div>
      </div>
      <div className="flex flex-wrap items-center justify-end gap-2">
        <StatusPill status={invoice.status} />
        {canRemind && <ReminderLink invoice={invoice} />}
      </div>
    </li>
  )
}

export function StudentHistory({ studentId, showInvoices, canRemind }: { studentId: number; showInvoices: boolean; canRemind: boolean }) {
  const { api } = useAuth()
  const [lessons, setLessons] = useState<StudentLesson[] | null>(null)
  const [invoices, setInvoices] = useState<Invoice[] | null>(null)
  const [lessonsError, setLessonsError] = useState<string | null>(null)
  const [invoicesError, setInvoicesError] = useState<string | null>(null)
  const students = useMemo(() => new StudentsGateway(api), [api])
  const billing = useMemo(() => new InvoicesGateway(api), [api])

  useEffect(() => {
    let current = true
    setLessons(null)
    setLessonsError(null)
    students
      .lessons(studentId)
      .then((result) => current && setLessons(result))
      .catch((failure: unknown) => current && setLessonsError(failureText(failure, 'Não foi possível carregar as aulas.')))
    return () => {
      current = false
    }
  }, [students, studentId])

  useEffect(() => {
    if (!showInvoices) return
    let current = true
    setInvoices(null)
    setInvoicesError(null)
    billing
      .ofStudent(studentId)
      .then((result) => current && setInvoices(result))
      .catch((failure: unknown) => current && setInvoicesError(failureText(failure, 'Não foi possível carregar as mensalidades.')))
    return () => {
      current = false
    }
  }, [billing, studentId, showInvoices])

  return (
    <Tabs defaultValue="lessons" className="gap-4">
      <TabsList className="h-auto self-start">
        <TabsTrigger value="lessons" className={TAB}>
          Presença e relatórios
        </TabsTrigger>
        {showInvoices && (
          <TabsTrigger value="invoices" className={TAB}>
            Mensalidades
          </TabsTrigger>
        )}
      </TabsList>
      <TabsContent value="lessons">
        {lessonsError && (
          <p role="alert" className="text-danger">
            {lessonsError}
          </p>
        )}
        {!lessonsError && lessons === null && <ListSkeleton rows={3} />}
        {lessons && lessons.length === 0 && (
          <EmptyState icon={ClipboardList} title="Nenhuma aula registrada" hint="A presença e o relatório de cada aula aparecem aqui." />
        )}
        {lessons && lessons.length > 0 && (
          <div className={listBox}>
            <ul className={listItems}>
              {lessons.map((lesson) => (
                <LessonRow key={lesson.lessonId} lesson={lesson} />
              ))}
            </ul>
          </div>
        )}
      </TabsContent>
      {showInvoices && (
        <TabsContent value="invoices">
          {invoicesError && (
            <p role="alert" className="text-danger">
              {invoicesError}
            </p>
          )}
          {!invoicesError && invoices === null && <ListSkeleton rows={3} />}
          {invoices && invoices.length === 0 && (
            <EmptyState icon={Banknote} title="Nenhuma mensalidade" hint="Elas são geradas pelas matrículas ativas." />
          )}
          {invoices && invoices.length > 0 && (
            <div className={listBox}>
              <ul className={listItems}>
                {invoices.map((invoice) => (
                  <InvoiceRow key={invoice.id} invoice={invoice} canRemind={canRemind} />
                ))}
              </ul>
            </div>
          )}
        </TabsContent>
      )}
    </Tabs>
  )
}
