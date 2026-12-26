import type { BaseRunner, BaseRunners } from '../models/normalizedGame.js'
import { RawKboGame } from '../dto/kboGameList.dto.js'

function toBool(value: unknown): boolean {
  if (value === null || value === undefined || value === '') return false
  const n = Number(value)
  return Number.isFinite(n) && n > 0
}

export function mapBases(raw: RawKboGame) {
  return {
    first: toBool(raw.B1_BAT_ORDER_NO),
    second: toBool(raw.B2_BAT_ORDER_NO),
    third: toBool(raw.B3_BAT_ORDER_NO)
  }
}

function runner(value: string | number | null | undefined): BaseRunner | null {
  const battingOrder = Number(value ?? 0)
  return Number.isInteger(battingOrder) && battingOrder >= 1 && battingOrder <= 9
    ? { battingOrder, name: null }
    : null
}

export function mapRunners(raw: RawKboGame): BaseRunners {
  return {
    first: runner(raw.B1_BAT_ORDER_NO),
    second: runner(raw.B2_BAT_ORDER_NO),
    third: runner(raw.B3_BAT_ORDER_NO)
  }
}
