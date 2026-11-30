import { type Process, subprocess } from "ags/process"
import { timeout } from "ags/time"

export const USAGE_LIMITS_PROJECT = "/home/dzack/gitclones/usage-limits"
export const USAGE_REFRESH_TIMEOUT_MS = 15_000

export const USAGE_LIMITS_JSON_COMMAND = [
  "uv",
  "run",
  "--no-sync",
  "--project",
  USAGE_LIMITS_PROJECT,
  "usage-limits",
  "--json",
] as const

export type CommandResult = {
  stdout: string
  stderr: string
  exitCode: number
  signaled: boolean
  timedOut: boolean
}

export function runCommandWithTimeout(
  command: readonly string[],
  timeoutMs: number,
): Promise<CommandResult> {
  return new Promise((resolve) => {
    let stdout = ""
    let stderr = ""
    let timedOut = false
    const child = subprocess(
      [...command],
      (output) => {
        stdout += output
      },
      (error) => {
        stderr += error
      },
    )
    const deadline = timeout(timeoutMs, () => {
      timedOut = true
      child.kill()
    })
    child.connect(
      "exit",
      (_process: Process, exitCode: number, signaled: boolean) => {
        deadline.cancel()
        resolve({ stdout, stderr, exitCode, signaled, timedOut })
      },
    )
  })
}
