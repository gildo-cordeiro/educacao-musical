import { Plus } from 'lucide-react'
import { Button } from './ui/button'

interface AddButtonProps {
  label: string
  onClick: () => void
  hidden?: boolean
}

export function AddButton({ label, onClick, hidden = false }: AddButtonProps) {
  if (hidden) return null
  return (
    <Button
      className="fixed right-5 bottom-24 z-10 size-14 rounded-full p-0 shadow-lg md:static md:h-11 md:w-auto md:gap-2 md:rounded-xl md:px-4 md:shadow-none"
      onClick={onClick}
    >
      <Plus strokeWidth={2} aria-hidden="true" className="size-7 md:hidden" />
      <span className="sr-only md:not-sr-only">{label}</span>
    </Button>
  )
}
