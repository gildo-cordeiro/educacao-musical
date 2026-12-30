import type { ReactNode } from 'react'
import { Logo } from './Logo'

export const AUTH_LINK = 'text-sm font-semibold underline underline-offset-4'

export function AuthCard({ children }: { children: ReactNode }) {
  return (
    <main className="flex min-h-dvh items-center justify-center bg-sidebar p-6">
      <div className="w-full max-w-sm overflow-hidden rounded-3xl bg-surface">
        <h1 className="m-0">
          <Logo className="block w-full" />
        </h1>
        {children}
      </div>
    </main>
  )
}
