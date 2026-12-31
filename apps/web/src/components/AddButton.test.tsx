import { cleanup, fireEvent, render, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { AddButton } from './AddButton'

afterEach(cleanup)

describe('AddButton', () => {
  it('is named by its label and calls back on click', () => {
    const onClick = vi.fn()
    render(<AddButton label="Novo instrumento" onClick={onClick} />)
    fireEvent.click(screen.getByRole('button', { name: 'Novo instrumento' }))
    expect(onClick).toHaveBeenCalledOnce()
  })

  it('renders nothing when hidden', () => {
    render(<AddButton label="Novo instrumento" onClick={() => {}} hidden />)
    expect(screen.queryByRole('button')).toBeNull()
  })
})
