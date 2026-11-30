import { subprocess } from "ags/process"
import { timeout } from "ags/time"

export const USAGE_LIMITS_PROJECT = "/home/dzack/gitclones/usage-limits"
export const USAGE_REFRESH_TIMEOUT_MS = 15_000

export const USAGE_LIMITS_JSON_COMMAND = [
  "uv",
  "run",
  "--project",
  USAGE_LIMITS_PROJECT,
  "usage-limits",
  "--json",
] as const
