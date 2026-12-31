import { useEffect, useRef } from 'react'

export interface ViewportSize {
  layoutHeight: number
  visualHeight: number
  visualOffsetTop: number
}

export function keyboardInset({ layoutHeight, visualHeight, visualOffsetTop }: ViewportSize): number {
  return Math.max(0, Math.round(layoutHeight - visualHeight - visualOffsetTop))
}

export function sheetMaxHeight({ layoutHeight, visualHeight }: ViewportSize): number {
  return Math.round(Math.min(layoutHeight, visualHeight) * 0.92)
}

export function useKeyboardAwareSheet<T extends HTMLElement>() {
  const ref = useRef<T>(null)

  useEffect(() => {
    const viewport = window.visualViewport
    if (!viewport) return
    function update() {
      const element = ref.current
      if (!element || !viewport) return
      const size = { layoutHeight: window.innerHeight, visualHeight: viewport.height, visualOffsetTop: viewport.offsetTop }
      element.style.setProperty('--keyboard-inset', `${keyboardInset(size)}px`)
      element.style.setProperty('--sheet-max-height', `${sheetMaxHeight(size)}px`)
    }
    update()
    viewport.addEventListener('resize', update)
    viewport.addEventListener('scroll', update)
    return () => {
      viewport.removeEventListener('resize', update)
      viewport.removeEventListener('scroll', update)
    }
  }, [])

  return ref
}

export function opensKeyboardOnFocus(): boolean {
  return typeof window.matchMedia === 'function' && window.matchMedia('(pointer: coarse)').matches
}

export function isTextField(target: EventTarget | null): target is HTMLElement {
  return target instanceof HTMLElement && target.matches('input:not([type=checkbox]):not([type=radio]):not([type=button]), textarea, select')
}
