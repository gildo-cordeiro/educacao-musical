import type { ReactNode } from 'react'
import { Dialog, DialogContent, DialogDescription, DialogTitle } from './ui/dialog'

interface ModalProps {
  title: string
  subtitle?: string
  onClose: () => void
  className?: string
  children: ReactNode
}

export function Modal({ title, subtitle, onClose, className, children }: ModalProps) {
  return (
    <Dialog open onOpenChange={(open) => !open && onClose()}>
      <DialogContent className={className}>
        <DialogTitle>{title}</DialogTitle>
        {subtitle && <DialogDescription>{subtitle}</DialogDescription>}
        <div className="mt-4">{children}</div>
      </DialogContent>
    </Dialog>
  )
}
