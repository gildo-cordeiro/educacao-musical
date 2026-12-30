import { clsx, type ClassValue } from 'clsx'
import { twMerge } from 'tailwind-merge'

export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs))
}

export const stackedField = 'flex-col items-start gap-1 leading-normal'

export const listBox = 'md:overflow-hidden md:rounded-2xl md:border-[1.5px] md:border-ink md:bg-surface'
export const listItems = 'm-0 flex list-none flex-col gap-2.5 p-0 md:block'
export const listRow =
  'rounded-2xl border-[1.5px] border-ink bg-surface md:rounded-none md:border-0 md:border-t md:border-ink/15 md:bg-transparent md:first:border-t-0'
