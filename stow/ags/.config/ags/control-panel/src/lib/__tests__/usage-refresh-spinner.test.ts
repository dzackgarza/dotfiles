import { execFileSync, spawn } from "node:child_process"
import { closeSync, mkdirSync, openSync, writeFileSync } from "node:fs"
import { afterAll, beforeAll, describe, expect, it } from "vitest"

const INSTANCE = `control-spinner-visual-${process.pid}`
const LOG = `/tmp/opencode/ags-refresh-spinner-${process.pid}.log`
const ARTIFACTS = `/tmp/opencode/ags-refresh-artifacts-${process.pid}`
let started = false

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
  providerSpinner: SpinnerSnapshot
  popoverSpinner: SpinnerSnapshot
  refreshSensitive: boolean | null
}

type HyprClient = {
  title: string
  at: [number, number]
  size: [number, number]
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
  const clients = JSON.parse(
    execFileSync("hyprctl", ["clients", "-j"], { encoding: "utf-8" }),
  ) as HyprClient[]
  const client = clients.find((candidate) => candidate.title === title)
  if (!client) throw new Error(`Cannot capture missing window: ${title}`)
  const [x, y] = client.at
  const [width, height] = client.size
  execFileSync("grim", [
    "-g",
    `${x},${y} ${width}x${height}`,
    `${ARTIFACTS}/${state}.png`,
  ])
}

beforeAll(() => {
  mkdirSync(ARTIFACTS, { recursive: true })
  const output = openSync(LOG, "w")
  spawn(
    "ags",
    ["run", `${import.meta.dirname}/usage-refresh-spinner-harness.tsx`],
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
}, 15_000)

afterAll(() => {
  if (started) execFileSync("ags", ["quit", "-i", INSTANCE])
})

describe("usage refresh rendering and lifecycle", () => {
  it("keeps readiness closed until the initial usage request completes", () => {
    const initial = request("snapshot")
    writeFileSync(`${ARTIFACTS}/initial.json`, JSON.stringify(initial, null, 2))
    expect(initial.loading).toBe(true)
    expect(initial.ready).toBe(false)
  })

  it("shares busy state, preserves spinner placement, and settles idle", () => {
    request("show")
    request("show-popover")
    const busy = request("refresh")
    writeFileSync(`${ARTIFACTS}/busy.json`, JSON.stringify(busy, null, 2))
    capture("Usage Limits Popover", "busy")
    expect(busy.loading).toBe(true)
    expect(busy.providerChildren.at(-1)?.type).toBe("spinner")
    expect(busy.providerSpinner?.visible).toBe(true)
    expect(busy.providerSpinner?.spinning).toBe(true)
    expect(busy.providerSpinner?.width).toBe(16)
    expect(busy.providerSpinner?.height).toBe(16)
    expect(busy.popoverSpinner?.visible).toBe(true)
    expect(busy.popoverSpinner?.spinning).toBe(true)
    expect(busy.refreshSensitive).toBe(false)

    const settled = request("await-settled")
    writeFileSync(`${ARTIFACTS}/idle.json`, JSON.stringify(settled, null, 2))
    capture("Usage Limits Popover", "idle")
    expect(settled.ready).toBe(true)
    expect(settled.loading).toBe(false)
    expect(settled.providerSpinner?.visible).toBe(false)
    expect(settled.providerSpinner?.spinning).toBe(false)
    expect(settled.popoverSpinner?.visible).toBe(false)
    expect(settled.popoverSpinner?.spinning).toBe(false)
    expect(settled.refreshSensitive).toBe(true)
  }, 30_000)

  it("does not start a queued rerun after repeated refresh requests", () => {
    const settled = request("refresh-three")
    writeFileSync(
      `${ARTIFACTS}/coalesced.json`,
      JSON.stringify(settled, null, 2),
    )
    expect(settled.loading).toBe(false)
    expect(settled.providerSpinner?.visible).toBe(false)
    expect(settled.refreshSensitive).toBe(true)
  }, 30_000)
})
