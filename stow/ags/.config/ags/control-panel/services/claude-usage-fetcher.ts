import {
  runCommandWithTimeout,
  USAGE_REFRESH_TIMEOUT_MS,
} from "../src/lib/usage-limits-command"
import { USAGE_LIMITS_JSON_COMMAND } from "../src/lib/usage-limits-json-command"

export interface UsageRow {
  identifier: string
  pct_used: number
  reset_at: string | null
  is_exhausted: boolean
  time_until_reset: string
}

export interface ModelAvailability {
  name: string
  available_now: boolean
  available_when: string | null
}

export interface SavedResets {
  available_count: number
  applicable_now_count: number
  usage_url: string
}

export interface CreditBalance {
  label: string
  amount: number
  minimum_for_use: number
}

export interface ProviderSnapshot {
  provider: string
  display_name: string
  status: "ok" | "error" | "rate_limited"
  rows: UsageRow[]
  availability: ModelAvailability[]
  metadata: Record<string, unknown>
  errors: Array<{ type: string; message: string }>
  account: string | null
  saved_resets: SavedResets | null
  credit_balance: CreditBalance | null
}

export function savedResetsText(resets: SavedResets): string {
  return `Saved resets: ${resets.available_count}`
}

export function creditBalanceText(balance: CreditBalance): string {
  return `${balance.label}: ${balance.amount} left (${balance.minimum_for_use} needed to use)`
}

export function creditBalanceLow(balance: CreditBalance): boolean {
  return balance.amount < balance.minimum_for_use
}

export interface UsageCollection {
  version: string
  captured_at: string
  providers: ProviderSnapshot[]
}

export async function fetchClaudeUsage(): Promise<UsageCollection> {
  const result = await runCommandWithTimeout(
    USAGE_LIMITS_JSON_COMMAND,
    USAGE_REFRESH_TIMEOUT_MS,
  )
  if (result.timedOut) {
    throw new Error(
      `usage-limits exceeded ${USAGE_REFRESH_TIMEOUT_MS / 1000} seconds`,
    )
  }
  if (result.signaled || result.exitCode !== 0) {
    throw new Error(
      result.stderr.trim() ||
        `usage-limits exited with status ${result.exitCode}`,
    )
  }
  return JSON.parse(result.stdout) as UsageCollection
}
