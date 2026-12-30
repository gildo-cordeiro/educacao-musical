import { cleanup, fireEvent, render, screen } from '@testing-library/react'
import { Users } from 'lucide-react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { EmptyState } from './EmptyState'

afterEach(cleanup)

describe('EmptyState', () => {
  it('shows the title, the hint and runs the action', () => {
    const onClick = vi.fn()
    render(<EmptyState icon={Users} title="Nenhum aluno cadastrado" hint="Cadastre o primeiro aluno." action={{ label: 'Novo aluno', onClick }} />)
    expect(screen.getByRole('heading', { name: 'Nenhum aluno cadastrado' })).toBeTruthy()
    expect(screen.getByText('Cadastre o primeiro aluno.')).toBeTruthy()
    fireEvent.click(screen.getByRole('button', { name: 'Novo aluno' }))
    expect(onClick).toHaveBeenCalledOnce()
  })

  it('works without hint and action', () => {
    render(<EmptyState icon={Users} title="Nada por aqui" />)
    expect(screen.queryByRole('button')).toBeNull()
  })
})
