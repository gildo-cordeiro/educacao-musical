import { listBox, listItems, listRow } from '../lib/utils'
import { Skeleton } from './ui/skeleton'

const bar = 'bg-ink/10'

export function ListSkeleton({ rows = 4, summary = false }: { rows?: number; summary?: boolean }) {
  return (
    <div role="status" aria-label="Carregando" className="flex flex-col gap-6">
      {summary && (
        <div className="grid grid-cols-2 gap-3 md:grid-cols-4 md:gap-4">
          {Array.from({ length: 4 }, (_, index) => (
            <Skeleton key={index} className={`h-20 rounded-2xl ${bar}`} />
          ))}
        </div>
      )}
      <div className={listBox}>
        <div className="hidden px-6 py-3.5 md:block">
          <Skeleton className={`h-3 w-1/3 ${bar}`} />
        </div>
        <ul className={listItems}>
          {Array.from({ length: rows }, (_, index) => (
            <li key={index} className={`${listRow} grid grid-cols-[minmax(0,1fr)_auto] items-center gap-x-4 gap-y-2 p-3.5 md:grid-cols-[2fr_1.3fr_1.5fr_1.7fr_100px] md:px-6 md:py-4`}>
              <Skeleton className={`h-5 w-3/5 ${bar} md:w-4/5`} />
              <Skeleton className={`h-6 w-16 rounded-full ${bar} md:order-last md:w-20`} />
              <Skeleton className={`col-span-2 h-4 w-4/5 ${bar} md:col-span-1`} />
              <Skeleton className={`col-span-2 hidden h-4 w-3/5 ${bar} md:col-span-1 md:block`} />
              <Skeleton className={`col-span-2 h-4 w-2/5 ${bar} md:col-span-1 md:w-4/5`} />
            </li>
          ))}
        </ul>
      </div>
    </div>
  )
}

export function DetailSkeleton() {
  return (
    <div role="status" aria-label="Carregando" className="flex flex-col gap-6">
      <div className="flex items-center gap-4">
        <Skeleton className={`size-14 rounded-full ${bar}`} />
        <Skeleton className={`h-8 w-56 ${bar}`} />
      </div>
      <Skeleton className={`h-40 rounded-2xl ${bar}`} />
      <Skeleton className={`h-32 rounded-2xl ${bar}`} />
    </div>
  )
}
