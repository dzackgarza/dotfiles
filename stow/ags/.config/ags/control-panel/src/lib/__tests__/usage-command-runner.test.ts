import { execFileSync, spawn } from "node:child_process"
import { closeSync, openSync } from "node:fs"
import { afterAll, beforeAll, describe, expect, it } from "vitest"

const INSTANCE = `usage-command-runner-${process.pid}`
const LOG = `/tmp/opencode/usage-command-runner-${process.pid}.log`
let started = false

beforeAll(() => {
  const output = openSync(LOG, "w")
  spawn(
    "ags",
    ["run", `${import.meta.dirname}/usage-command-runner-harness.tsx`],
    {
      stdio: ["ignore", output, output],
      detached: true,
      env: { ...process.env, USAGE_TEST_INSTANCE: INSTANCE },
    },
  ).unref()
  closeSync(output)
  execFileSync(
    "timeout",
    [
      "10",
      "bash",
      "-c",
      `until ags list | grep -qx ${INSTANCE}; do sleep 0.1; done`,
    ],
    { stdio: "inherit" },
  )
  started = true
}, 15_000)

afterAll(() => {
  if (started) execFileSync("ags", ["quit", "-i", INSTANCE])
})

describe("usage command runner", () => {
  it("terminates the real child process at the deadline", () => {
    const result = JSON.parse(
      execFileSync("ags", ["request", "-i", INSTANCE, "timeout"], {
        encoding: "utf-8",
        timeout: 5_000,
      }),
    ) as {
      stdout: string
      exitCode: number
      signaled: boolean
      timedOut: boolean
    }

    expect(result.timedOut).toBe(true)
    expect(result.signaled).toBe(true)
    expect(result.stdout).toBe("")
  })
})
