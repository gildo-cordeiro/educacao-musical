import type { FeeDifference } from '../pages/enrollmentsGateway'
import { monthTitle, shiftMonth } from './months'

export interface FeeGroup {
  key: string
  planName: string
  instrumentNames: string[]
  currentFee: number
  planFee: number
  members: FeeDifference[]
  preselected: boolean
}

export function groupFeeDifferences(differences: FeeDifference[]): FeeGroup[] {
  const groups = new Map<string, FeeGroup>()
  for (const item of differences) {
    const key = `${item.planName}|${item.currentFee}|${item.planFee}`
    const group = groups.get(key) ?? {
      key,
      planName: item.planName,
      instrumentNames: [],
      currentFee: item.currentFee,
      planFee: item.planFee,
      members: [],
      preselected: false,
    }
    group.members.push(item)
    if (!group.instrumentNames.includes(item.instrumentName)) group.instrumentNames.push(item.instrumentName)
    groups.set(key, group)
  }
  const result = [...groups.values()]
  const largestOfPlan = new Map<string, FeeGroup>()
  for (const group of result) {
    const key = `${group.planName}|${group.planFee}`
    const largest = largestOfPlan.get(key)
    if (!largest || group.members.length > largest.members.length) largestOfPlan.set(key, group)
  }
  for (const group of result) group.preselected = largestOfPlan.get(`${group.planName}|${group.planFee}`) === group
  return result
}

export interface ReadjustmentMonth {
  value: string
  label: string
}

export function readjustmentMonths(currentMonth: string): ReadjustmentMonth[] {
  return [0, 1].map((delta) => {
    const month = shiftMonth(currentMonth, delta)
    const title = monthTitle(month)
    return { value: month.slice(0, 7), label: title.charAt(0).toUpperCase() + title.slice(1) }
  })
}

export function monthlyIncrease(group: FeeGroup): number {
  return (group.planFee - group.currentFee) * group.members.length
}
