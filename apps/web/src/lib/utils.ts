import { clsx, type ClassValue } from 'clsx'
import { twMerge } from 'tailwind-merge'

export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs))
}

export const stackedField = 'flex-col items-start gap-1 leading-normal'

export const listBox = 'md:overflow-hidden md:rounded-2xl md:border md:border-line md:shadow-card md:bg-surface'
export const listItems = 'list-enter m-0 flex list-none flex-col gap-2.5 p-0 md:block'
export const listRow =
  'rounded-2xl border border-line bg-surface shadow-card transition-colors md:rounded-none md:border-0 md:border-t md:bg-transparent md:shadow-none md:hover:bg-ink/[.04] md:first:border-t-0'

export const fabClearance = 'pb-24 md:pb-0'
