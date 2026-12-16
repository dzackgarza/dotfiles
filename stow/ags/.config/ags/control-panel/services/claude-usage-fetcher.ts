import * as z from "zod"

import {
  runCommandWithTimeout,
  USAGE_REFRESH_TIMEOUT_MS,
} from "../src/lib/usage-limits-command"
import { USAGE_LIMITS_JSON_COMMAND } from "../src/lib/usage-limits-json-command"

const usageRowSchema = z.looseObject({
  identifier: z.string(),
  pct_used: z.number(),
  reset_at: z.string().nullable(),
  is_exhausted: z.boolean(),
  time_until_reset: z.string(),
})
export type UsageRow = z.infer<typeof usageRowSchema>

const modelAvailabilitySchema = z.looseObject({
  name: z.string(),
  available_now: z.boolean(),
  available_when: z.string().nullable(),
})
export type ModelAvailability = z.infer<typeof modelAvailabilitySchema>

const savedResetsSchema = z.looseObject({
  available_count: z.number(),
  applicable_now_count: z.number(),
  usage_url: z.string(),
})
export type SavedResets = z.infer<typeof savedResetsSchema>

const providerSnapshotSchema = z.looseObject({
  provider: z.string(),
  display_name: z.string(),
  status: z.enum(["ok", "error", "rate_limited"]),
  rows: z.array(usageRowSchema),
  availability: z.array(modelAvailabilitySchema),
  metadata: z.record(z.string(), z.unknown()),
  errors: z.array(z.looseObject({ type: z.string(), message: z.string() })),
  account: z.string().nullable(),
  saved_resets: savedResetsSchema.nullable(),
})
export type ProviderSnapshot = z.infer<typeof providerSnapshotSchema>

const usageCollectionSchema = z.looseObject({
  version: z.string(),
  captured_at: z.string(),
  providers: z.array(providerSnapshotSchema),
})
export type UsageCollection = z.infer<typeof usageCollectionSchema>

function formatDollars(value: number): string {
  return value < 0 ? `-$${(-value).toFixed(2)}` : `$${value.toFixed(2)}`
}

export function getProviderBalance(provider: ProviderSnapshot): string | null {
  if (provider.errors.length > 0) return null
  if (
    provider.provider === "claude-console" ||
    provider.provider === "claude-duet"
  ) {
    return formatDollars(z.number().parse(provider.metadata.balance))
  }
  if (
    provider.provider === "deepseek" &&
    provider.metadata &&
    typeof provider.metadata.total_balance === "string"
  ) {
    const value = parseFloat(provider.metadata.total_balance)
    if (!isNaN(value)) return formatDollars(value)
  }
  return null
}

export function savedResetsText(resets: SavedResets): string {
  return `Saved resets: ${resets.available_count}`
}

export function claudeUsageFromJson(stdout: string): UsageCollection {
  return usageCollectionSchema.parse(JSON.parse(stdout))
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
  return claudeUsageFromJson(result.stdout)
}
