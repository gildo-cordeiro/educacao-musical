import { useEffect, useState } from 'react'

const QUERY = '(min-width: 768px)'

function matches(): boolean {
  return typeof window.matchMedia !== 'function' || window.matchMedia(QUERY).matches
}

export function useIsDesktop(): boolean {
  const [desktop, setDesktop] = useState(matches)
  useEffect(() => {
    if (typeof window.matchMedia !== 'function') return
    const query = window.matchMedia(QUERY)
    const update = () => setDesktop(query.matches)
    query.addEventListener('change', update)
    update()
    return () => query.removeEventListener('change', update)
  }, [])
  return desktop
}
