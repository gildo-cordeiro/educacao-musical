import { describe, expect, it } from 'vitest'
import {
  addMonths,
  buildEntries,
  dayHasClasses,
  findSlot,
  hourBounds,
  monthDays,
  placeEntries,
  shiftView,
  shortStudents,
  slotFromPointer,
  slotRule,
  spotsText,
  splitPeriod,
  viewRange,
  viewTitle,
  type CalendarEntry,
  type Filters,
} from './calendar'
import type { Holiday, Lesson } from './lessons'
import type { Slot } from '../pages/slotsGateway'
import type { Lead } from './leads'

function slot(overrides: Partial<Slot> = {}): Slot {
  return {
    id: 1,
    teacherId: 1,
    teacherName: 'Marcos Teixeira',
    roomId: 1,
    roomName: 'Sala 1',
    weekday: 3,
    startTime: '16:00:00',
    durationMin: 60,
    kind: 'individual',
    capacity: 1,
    active: true,
    students: [],
    ...overrides,
  }
}

function lesson(overrides: Partial<Lesson> = {}): Lesson {
  return {
    id: 10,
    date: '2026-12-30',
    startTime: '16:00:00',
    durationMin: 60,
    status: 'scheduled',
    report: null,
    roomId: 1,
    roomName: 'Sala 1',
    teacherId: 1,
    teacherName: 'Marcos Teixeira',
    makeupForDate: null, movedFromDate: null, movedToDate: null,
    attendance: [{ studentId: 1, studentName: 'Helena Martins', status: null, note: null, makeup: null }],
    ...overrides,
  }
}

const filters: Filters = { showFree: true, showInactive: false, hiddenTeachers: new Set() }
const noHolidays = new Map<string, Holiday>()
const student = { enrollmentId: 1, studentId: 1, studentName: 'Helena Martins' }

describe('calendar periods', () => {
  it('lists the weeks that cover a month, starting on Monday', () => {
    const december = monthDays('2026-12-15')
    expect(december).toHaveLength(35)
    expect(december[0]).toBe('2026-11-30')
    expect(december[34]).toBe('2027-01-03')
    expect(monthDays('2027-02-10')).toHaveLength(28)
    expect(monthDays('2027-05-10')).toHaveLength(42)
  })

  it('gives the range of each view', () => {
    expect(viewRange('day', '2026-12-30')).toEqual({ from: '2026-12-30', to: '2026-12-30' })
    expect(viewRange('week', '2026-12-30')).toEqual({ from: '2026-12-28', to: '2027-01-03' })
    expect(viewRange('month', '2026-12-30')).toEqual({ from: '2026-11-30', to: '2027-01-03' })
  })

  it('splits a period into calls of at most 31 days', () => {
    expect(splitPeriod('2026-11-30', '2027-01-03')).toEqual([
      { from: '2026-11-30', to: '2026-12-30' },
      { from: '2026-12-31', to: '2027-01-03' },
    ])
    expect(splitPeriod('2026-12-30', '2026-12-30')).toEqual([{ from: '2026-12-30', to: '2026-12-30' }])
    const parts = splitPeriod('2027-03-29', '2027-05-09')
    expect(parts).toHaveLength(2)
    expect(parts[0]).toEqual({ from: '2027-03-29', to: '2027-04-28' })
    expect(parts[1]?.to).toBe('2027-05-09')
  })

  it('moves by day, week or month without leaving the month short', () => {
    expect(shiftView('day', '2026-12-31', 1)).toBe('2027-01-01')
    expect(shiftView('week', '2026-12-30', -1)).toBe('2026-12-23')
    expect(shiftView('month', '2027-01-31', 1)).toBe('2027-02-28')
    expect(addMonths('2026-12-15', 1)).toBe('2027-01-15')
    expect(addMonths('2026-01-15', -1)).toBe('2025-12-15')
  })

  it('titles each view', () => {
    expect(viewTitle('month', '2026-12-30')).toBe('Dezembro de 2026')
    expect(viewTitle('week', '2026-12-30')).toBe('28 dez – 3 jan 2027')
    expect(viewTitle('day', '2026-12-30')).toBe('Qua 30 dez 2026')
  })

  it('turns a click height into a half hour', () => {
    expect(slotFromPointer(0, 48, 9)).toBe('09:00')
    expect(slotFromPointer(24, 48, 9)).toBe('09:30')
    expect(slotFromPointer(48 * 3 + 30, 48, 9)).toBe('12:30')
  })
})

describe('calendar entries', () => {
  it('shows lessons of the day and the free slots from today on', () => {
    const slots = [slot({ id: 1, students: [student] }), slot({ id: 2, startTime: '15:00:00' })]
    const entries = buildEntries('2026-12-30', [lesson()], slots, noHolidays, '2026-12-30', filters)
    expect(entries.map((entry) => entry.type)).toEqual(['lesson', 'free'])
    expect(entries[1]?.startTime).toBe('15:00')
  })

  it('does not show free slots in the past, on holidays or when hidden', () => {
    const slots = [slot({ id: 2 })]
    expect(buildEntries('2026-12-23', [], slots, noHolidays, '2026-12-30', filters)).toEqual([])
    expect(buildEntries('2026-12-30', [], slots, new Map([['2026-12-30', { date: '2026-12-30', name: null }]]), '2026-12-30', filters)).toEqual([])
    expect(buildEntries('2026-12-30', [], slots, noHolidays, '2026-12-30', { ...filters, showFree: false })).toEqual([])
  })

  it('shows inactive slots only when asked', () => {
    const slots = [slot({ id: 3, active: false })]
    expect(buildEntries('2026-12-30', [], slots, noHolidays, '2026-12-30', filters)).toEqual([])
    expect(buildEntries('2026-12-30', [], slots, noHolidays, '2026-12-30', { ...filters, showFree: false, showInactive: true })).toHaveLength(1)
  })

  it('hides the teachers that were unchecked', () => {
    const slots = [slot({ id: 2 })]
    const hidden = { ...filters, hiddenTeachers: new Set([1]) }
    expect(buildEntries('2026-12-30', [lesson()], slots, noHolidays, '2026-12-30', hidden)).toEqual([])
  })

  it('finds the weekly slot of a lesson, but not of a make-up', () => {
    const slots = [slot({ id: 7, students: [student] })]
    expect(findSlot(lesson(), slots)?.id).toBe(7)
    expect(findSlot(lesson({ makeupForDate: '2026-12-23' }), slots)).toBeNull()
    expect(findSlot(lesson({ teacherId: 2 }), slots)).toBeNull()
  })

  it('names a lesson briefly', () => {
    expect(shortStudents(lesson(), null)).toBe('Helena M.')
    expect(shortStudents(lesson({ makeupForDate: '2026-12-23' }), null)).toBe('Rep. Helena M.')
    expect(shortStudents(lesson(), slot({ kind: 'group', capacity: 6 }))).toBe('Grupo (1)')
  })

  it('marks the days with classes from the weekly slots', () => {
    const slots = [slot({ students: [student] })]
    expect(dayHasClasses('2026-12-30', slots)).toBe(true)
    expect(dayHasClasses('2026-12-31', slots)).toBe(false)
    expect(dayHasClasses('2026-12-30', [slot({ students: [student], active: false })])).toBe(false)
  })
})

describe('calendar layout', () => {
  const entry = (key: string, startTime: string, durationMin = 60): CalendarEntry => ({
    type: 'free',
    key,
    date: '2026-12-30',
    startTime,
    durationMin,
    slot: slot(),
  })

  it('puts lessons at the same time side by side', () => {
    const placed = placeEntries([entry('a', '16:00'), entry('b', '16:00'), entry('c', '17:00')])
    const byKey = Object.fromEntries(placed.map((item) => [item.entry.key, item]))
    expect(byKey.a).toMatchObject({ column: 0, columns: 2 })
    expect(byKey.b).toMatchObject({ column: 1, columns: 2 })
    expect(byKey.c).toMatchObject({ column: 0, columns: 1 })
  })

  it('shares the width of lessons that only overlap in part', () => {
    const placed = placeEntries([entry('a', '16:00', 90), entry('b', '17:00')])
    expect(placed.map((item) => [item.column, item.columns])).toEqual([
      [0, 2],
      [1, 2],
    ])
  })

  it('grows the hours to fit early and late lessons', () => {
    expect(hourBounds([entry('a', '16:00')])).toEqual({ from: 8, to: 21 })
    expect(hourBounds([entry('a', '07:30'), entry('b', '21:30')])).toEqual({ from: 7, to: 23 })
  })
})

describe('slot text', () => {
  it('says when the weekly slot repeats', () => {
    expect(slotRule(slot({ weekday: 3, durationMin: 50 }))).toBe('Toda quarta-feira · 16:00 às 16:50')
  })

  it('counts the spots', () => {
    expect(spotsText(slot())).toBe('Livre')
    expect(spotsText(slot({ students: [student] }))).toBe('Ocupado')
    expect(spotsText(slot({ kind: 'group', capacity: 2, students: [student, { ...student, studentId: 2 }] }))).toBe('2 de 2 vagas · cheio')
  })
})

describe('buildEntries with trial classes', () => {
  const lead = (overrides: Partial<Lead> = {}): Lead => ({
    id: 7, name: 'Paulo Lima', phone: null, instrumentId: 1, instrumentName: 'Violão', teacherId: 4, teacherName: 'Rodrigo', trialClassAt: '2026-12-31T15:00:00-03:00', status: 'scheduled', studentId: null, ...overrides,
  })
  const noFree: Filters = { showFree: false, showInactive: false, hiddenTeachers: new Set() }
  const build = (trials: Lead[], filters: Filters = noFree, date = '2026-12-31') => buildEntries(date, [], [], new Map(), '2026-12-30', filters, trials)

  it('places a scheduled trial class on its day, in school time, for one hour', () => {
    const entries = build([lead()])
    expect(entries).toHaveLength(1)
    expect(entries[0]).toMatchObject({ type: 'trial', key: 'trial-7', date: '2026-12-31', startTime: '15:00', durationMin: 60 })
  })

  it('leaves out other days, leads with a result and the teachers the user hid', () => {
    expect(build([lead()], noFree, '2027-01-01')).toEqual([])
    expect(build([lead({ status: 'attended' }), lead({ id: 8, status: 'dropped' }), lead({ id: 9, trialClassAt: null })])).toEqual([])
    expect(build([lead()], { ...noFree, hiddenTeachers: new Set([4]) })).toEqual([])
  })

  it('keeps a trial class that has no teacher yet', () => {
    expect(build([lead({ teacherId: null, teacherName: null })], { ...noFree, hiddenTeachers: new Set([4]) })).toHaveLength(1)
  })
})
