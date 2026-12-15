import Gio from "gi://Gio?version=2.0"
import { timeout } from "ags/time"

export const USAGE_REFRESH_TIMEOUT_MS = 15_000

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
    let timedOut = false
    const proc = Gio.Subprocess.new(
      [...command],
      Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_PIPE,
    )
    const deadline = timeout(timeoutMs, () => {
      timedOut = true
      proc.force_exit()
    })
    proc.communicate_utf8_async(null, null, (_source, result) => {
      deadline.cancel()
      const [, stdout, stderr] = proc.communicate_utf8_finish(result)
      const signaled = proc.get_if_signaled()
      const exitCode = proc.get_if_exited() ? proc.get_exit_status() : -1
      resolve({
        stdout: stdout ?? "",
        stderr: stderr ?? "",
        exitCode,
        signaled,
        timedOut,
      })
    })
  })
}
