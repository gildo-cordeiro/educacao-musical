import { afterEach, describe, expect, it, vi } from 'vitest'
import { isTextField, keyboardInset, opensKeyboardOnFocus, sheetMaxHeight } from './keyboard'

afterEach(() => vi.unstubAllGlobals())

describe('keyboardInset', () => {
  it('is zero when the keyboard does not cover the page', () => {
    expect(keyboardInset({ layoutHeight: 800, visualHeight: 800, visualOffsetTop: 0 })).toBe(0)
  })

  it('is the part of the page under the keyboard', () => {
    expect(keyboardInset({ layoutHeight: 800, visualHeight: 500, visualOffsetTop: 0 })).toBe(300)
  })

  it('discounts the scroll of the visual viewport', () => {
    expect(keyboardInset({ layoutHeight: 800, visualHeight: 500, visualOffsetTop: 120 })).toBe(180)
  })

  it('never goes negative', () => {
    expect(keyboardInset({ layoutHeight: 800, visualHeight: 800, visualOffsetTop: 40 })).toBe(0)
  })
})

describe('sheetMaxHeight', () => {
  it('keeps the sheet inside what the keyboard leaves visible', () => {
    expect(sheetMaxHeight({ layoutHeight: 800, visualHeight: 500, visualOffsetTop: 0 })).toBe(460)
    expect(sheetMaxHeight({ layoutHeight: 800, visualHeight: 800, visualOffsetTop: 0 })).toBe(736)
  })
})

describe('opensKeyboardOnFocus', () => {
  it('is true on touch screens and false with a mouse', () => {
    vi.stubGlobal('matchMedia', (query: string) => ({ matches: query === '(pointer: coarse)' }))
    expect(opensKeyboardOnFocus()).toBe(true)
    vi.stubGlobal('matchMedia', () => ({ matches: false }))
    expect(opensKeyboardOnFocus()).toBe(false)
  })
})

describe('isTextField', () => {
  it('accepts inputs that open the keyboard and rejects buttons and checkboxes', () => {
    const text = document.createElement('input')
    const check = document.createElement('input')
    check.type = 'checkbox'
    expect(isTextField(text)).toBe(true)
    expect(isTextField(check)).toBe(false)
    expect(isTextField(document.createElement('button'))).toBe(false)
    expect(isTextField(null)).toBe(false)
  })
})
