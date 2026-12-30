import { useState, type ComponentProps } from 'react'
import { Input } from './ui/input'

export function PasswordInput(props: Omit<ComponentProps<typeof Input>, 'type'>) {
  const [visible, setVisible] = useState(false)
  return (
    <span className="relative flex w-full">
      <Input {...props} type={visible ? 'text' : 'password'} className="pr-24" />
      <button
        type="button"
        onClick={() => setVisible((current) => !current)}
        className="absolute inset-y-0 right-3 cursor-pointer rounded text-[13px] font-semibold underline underline-offset-2 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring"
      >
        {visible ? 'Ocultar senha' : 'Mostrar senha'}
      </button>
    </span>
  )
}
