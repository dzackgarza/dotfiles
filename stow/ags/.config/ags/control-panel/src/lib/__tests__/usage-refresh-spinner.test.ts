import { execFileSync, spawn } from "node:child_process"
import { closeSync, mkdirSync, openSync, writeFileSync } from "node:fs"
import { afterAll, beforeAll, describe, expect, it } from "vitest"

const INSTANCE = `control-spinner-visual-${process.pid}`
const LOG = `${process.env.AI_REVIEW_CI_ARTIFACTS_DIR ?? "/tmp/opencode"}/ags-refresh-spinner-${process.pid}.log`
const ARTIFACTS = `${process.env.AI_REVIEW_CI_ARTIFACTS_DIR ?? "/tmp/opencode"}/ags-refresh-artifacts-${process.pid}`
let started = false
let application: ReturnType<typeof spawn> | undefined
let initialSnapshot: PanelSnapshot | null = null

type ChildSnapshot = {
  type: "container" | "provider" | "spinner"
  visible: boolean
}

type SpinnerSnapshot = {
  visible: boolean
  spinning: boolean
  width: number
  height: number
} | null

type PanelSnapshot = {
  command: string
  ready: boolean
  loading: boolean
  actionError: string
  windowVisible: boolean
  popoverVisible: boolean
  providerChildren: ChildSnapshot[]
  providerCount: number
  providerSpinner: SpinnerSnapshot
  popoverSpinner: SpinnerSnapshot
  refreshSensitive: boolean | null
  updatedText: string | null
  refreshStatus: string | null
  progressOrientations: number[]
}

function request(command: string): PanelSnapshot {
  return JSON.parse(
    execFileSync("ags", ["request", "-i", INSTANCE, command], {
      encoding: "utf-8",
      timeout: 25_000,
    }),
  ) as PanelSnapshot
}

function capture(title: string, state: string): void {
  execFileSync("grim", [
    `${ARTIFACTS}/${state}-${title.replaceAll(" ", "-")}.png`,
  ])
}

beforeAll(() => {
  mkdirSync(ARTIFACTS, { recursive: true })
  const output = openSync(LOG, "w")
  application = spawn(
    "ags",
    ["run", `${import.meta.dirname}/usage-refresh-spinner-harness.tsx`],
    {
      stdio: ["ignore", output, output],
      env: { ...process.env, USAGE_TEST_INSTANCE: INSTANCE },
    },
  )
  application.unref()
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
  execFileSync(
    "timeout",
    [
      "10",
      "bash",
      "-c",
      `until ags request -i ${INSTANCE} snapshot >>${LOG} 2>&1; do sleep 0.1; done`,
    ],
    { stdio: "inherit" },
  )
  started = true
  initialSnapshot = request("snapshot")
  execFileSync(
    "timeout",
    [
      "20",
      "bash",
      "-c",
      `until ags request -i ${INSTANCE} snapshot | jq -e '.providerCount > 0' >/dev/null 2>&1; do sleep 0.1; done`,
    ],
    { stdio: "inherit" },
  )
}, 35_000)

afterAll(() => {
  try {
    if (started) execFileSync("ags", ["quit", "-i", INSTANCE], { timeout: 5_000 })
  } finally {
    application?.kill("SIGTERM")
  }
})

describe("usage refresh rendering and lifecycle", () => {
  it("keeps readiness closed until the initial usage request completes", () => {
    writeFileSync(
      `${ARTIFACTS}/initial.json`,
      JSON.stringify(initialSnapshot, null, 2),
    )
    expect(initialSnapshot?.loading).toBe(true)
    expect(initialSnapshot?.ready).toBe(false)
  })

  it("shares busy state, preserves spinner placement, and settles idle", () => {
    request("show")
    request("show-popover")
    const busy = request("refresh")
    writeFileSync(`${ARTIFACTS}/busy.json`, JSON.stringify(busy, null, 2))
    capture("Usage Limits Popover", "busy")
    expect(busy.loading).toBe(true)
    expect(busy.popoverVisible).toBe(true)
    expect(busy.providerChildren.at(-1)?.type).toBe("spinner")
    expect(busy.providerSpinner?.visible).toBe(true)
    expect(busy.providerSpinner?.spinning).toBe(true)
    expect(busy.providerSpinner?.width).toBe(16)
    expect(busy.providerSpinner?.height).toBe(16)
    expect(busy.popoverSpinner?.visible).toBe(true)
    expect(busy.popoverSpinner?.spinning).toBe(true)
    expect(busy.refreshSensitive).toBe(false)
    expect([...new Set(busy.progressOrientations)]).toEqual([1])

    const settled = request("refresh-three")
    writeFileSync(`${ARTIFACTS}/idle.json`, JSON.stringify(settled, null, 2))
    capture("Usage Limits Popover", "idle")
    expect(settled.ready).toBe(true)
    expect(settled.loading).toBe(false)
    expect(settled.providerSpinner?.visible).toBe(false)
    expect(settled.providerSpinner?.spinning).toBe(false)
    expect(settled.popoverSpinner?.visible).toBe(false)
    expect(settled.popoverSpinner?.spinning).toBe(false)
    expect(settled.refreshSensitive).toBe(true)

    const reopened = request("show-popover")
    expect(reopened.popoverVisible).toBe(true)
    expect(reopened.loading).toBe(true)
    execFileSync("sleep", ["1.6"])
    const duringRefresh = request("snapshot")
    expect(duringRefresh.refreshStatus).toMatch(/^Refreshing… [1-9]\d*s$/)

    const afterReopen = request("await-settled")
    const initialUpdated = afterReopen.updatedText
    execFileSync("sleep", ["1.6"])
    const ticked = request("snapshot")
    writeFileSync(
      `${ARTIFACTS}/ticked.json`,
      JSON.stringify({ afterReopen, ticked }, null, 2),
    )
    expect(ticked.popoverVisible).toBe(true)
    expect(ticked.updatedText).not.toBe(initialUpdated)
  }, 45_000)
})
