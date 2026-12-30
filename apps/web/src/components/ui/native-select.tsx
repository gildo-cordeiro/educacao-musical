import type { ComponentProps } from 'react'
import { cn } from '../../lib/utils'

function NativeSelect({ className, ...props }: ComponentProps<'select'>) {
  return (
    <select
      data-slot="native-select"
      className={cn(
        'min-h-11 w-full rounded-xl border-[1.5px] border-ink bg-surface px-3 text-[15px] outline-none focus-visible:ring-2 focus-visible:ring-ink focus-visible:ring-offset-2 disabled:opacity-50',
        className,
      )}
      {...props}
    />
  )
}

export { NativeSelect }
