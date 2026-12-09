import type { UsageCollection } from "../../services/claude-usage-fetcher"

export function usageFetchFailure(error: unknown, now: Date): UsageCollection {
  const message = error instanceof Error ? error.message : String(error)
  return {
    version: "1",
    captured_at: now.toISOString(),
    providers: [
      {
        provider: "usage-limits",
        display_name: "usage-limits",
        status: "error",
        rows: [],
        availability: [],
        metadata: {},
        errors: [{ type: "fetch", message }],
        account: null,
        saved_resets: null,
        credit_balance: null,
      },
    ],
  }
}

export function formatUpdatedAgo(capturedAt: string, now: Date): string {
  const captured = new Date(capturedAt)
  if (capturedAt === "" || Number.isNaN(captured.getTime())) {
    return "Not yet updated"
  }
  const seconds = Math.max(0, Math.floor((now.getTime() - captured.getTime()) / 1000))
  if (seconds < 60) return `Updated ${seconds} sec ago`
  const minutes = Math.floor(seconds / 60)
  if (minutes < 60) return `Updated ${minutes} min ago`
  return `Updated ${Math.floor(minutes / 60)} h ago`
}
