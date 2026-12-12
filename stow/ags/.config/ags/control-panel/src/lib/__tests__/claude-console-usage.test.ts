import { execFileSync, spawn, spawnSync } from "node:child_process"
import { closeSync, mkdirSync, openSync, writeFileSync } from "node:fs"
import { afterAll, beforeAll, describe, expect, it } from "vitest"
import * as z from "zod"

const INSTANCE = `claude-console-visual-${process.pid}`
const LOG = `${process.env.AI_REVIEW_CI_ARTIFACTS_DIR ?? "/tmp/opencode"}/ags-claude-console-${process.pid}.log`
const ARTIFACTS = `${process.env.AI_REVIEW_CI_ARTIFACTS_DIR ?? "/tmp/opencode"}/ags-claude-console-artifacts-${process.pid}`
let application: ReturnType<typeof spawn> | undefined
let started = false

const pointSchema = z.tuple([z.number(), z.number()])
const clientSchema = z.object({
  title: z.string(),
  at: pointSchema,
  size: pointSchema,
})
const layerSchema = z.object({
  x: z.number(),
  y: z.number(),
  w: z.number(),
  h: z.number(),
  pid: z.number(),
})
const monitorsSchema = z.record(
  z.string(),
  z.object({
    levels: z.record(z.string(), z.array(layerSchema)),
  }),
)

const snapshotSchema = z.object({
  processId: z.number(),
  case: z.string(),
  surface: z.enum(["icon", "popover"]),
  icons: z.array(
    z.object({
      tooltip: z.string(),
      sublabels: z.array(z.string()),
    }),
  ),
  sections: z.array(
    z.object({
      title: z.string().nullable(),
      texts: z.array(z.string()),
    }),
  ),
})
type Snapshot = z.infer<typeof snapshotSchema>
const snapshots: Snapshot[] = []

function request(command: string): Snapshot {
  const output = execFileSync("ags", ["request", "-i", INSTANCE, command], {
    encoding: "utf-8",
    timeout: 25_000,
  })
  return snapshotSchema.parse(JSON.parse(output))
}

function hyprctlOutput(kind: "clients" | "layers"): string {
  const result = spawnSync("hyprctl", [kind, "-j"], {
    encoding: "utf-8",
    env: { ...process.env, XDG_RUNTIME_DIR: "/run/user/1000" },
  })
  if (result.status !== 0 || result.error) {
    throw new Error(
      JSON.stringify({
        status: result.status,
        signal: result.signal,
        error: result.error?.message,
        stderr: result.stderr,
      }),
    )
  }
  return result.stdout
}

function captureGeometry(
  surface: "icon" | "popover",
  processId: number,
): string {
  if (surface === "popover") {
    const output = hyprctlOutput("layers")
    const monitors = monitorsSchema.parse(JSON.parse(output))
    const layers = Object.values(monitors).flatMap((monitor) =>
      Object.values(monitor.levels).flat(),
    )
    const layer = layers.find((candidate) => candidate.pid === processId)
    if (layer === undefined) {
      throw new Error(`no layer-shell surface for process ${processId}`)
    }
    return `${layer.x},${layer.y} ${layer.w}x${layer.h}`
  }
  const output = hyprctlOutput("clients")
  const clients = z.array(clientSchema).parse(JSON.parse(output))
  const client = clients.find(
    (candidate) => candidate.title === "Claude Console test",
  )
  if (client === undefined)
    throw new Error("Claude Console test window not found")
  const [x, y] = client.at
  const [width, height] = client.size
  return `${x},${y} ${width}x${height}`
}

function capture(
  name: string,
  surface: "icon" | "popover",
  processId: number,
): void {
  const geometry = captureGeometry(surface, processId)
  execFileSync("grim", ["-g", geometry, `${ARTIFACTS}/${name}-${surface}.png`])
}

beforeAll(() => {
  mkdirSync(ARTIFACTS, { recursive: true })
  const output = openSync(LOG, "w")
  application = spawn(
    "ags",
    ["run", `${import.meta.dirname}/claude-console-usage-harness.tsx`],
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
  request("surface-popover")
  request("surface-icon")
  for (const name of ["positive", "zero", "overdrawn", "mixed"]) {
    request(`case-${name}`)
    for (const surface of ["icon", "popover"] as const) {
      const snapshot = request(`surface-${surface}`)
      snapshots.push(snapshot)
      capture(name, surface, snapshot.processId)
    }
  }
}, 45_000)

afterAll(() => {
  try {
    if (started)
      execFileSync("ags", ["quit", "-i", INSTANCE], { timeout: 5_000 })
  } finally {
    application?.kill("SIGTERM")
  }
  for (const snapshot of snapshots) {
    writeFileSync(
      `${ARTIFACTS}/${snapshot.case}-${snapshot.surface}.json`,
      JSON.stringify(snapshot, null, 2),
    )
  }
})

function snapshotFor(name: string, surface: "icon" | "popover"): Snapshot {
  const snapshot = snapshots.find(
    (candidate) => candidate.case === name && candidate.surface === surface,
  )
  if (snapshot === undefined)
    throw new Error(`missing ${name}/${surface} evidence`)
  return snapshot
}

describe("Claude Console balance and failure rendering", () => {
  it("shows the positive Console balance", () => {
    expect(snapshotFor("positive", "icon").icons[0].sublabels).toEqual([
      "$144.57",
    ])
  })

  it("shows a zero Console balance without losing its currency form", () => {
    expect(snapshotFor("zero", "icon").icons[0].sublabels).toEqual(["$0.00"])
  })

  it("shows an overdrawn Console balance with its sign", () => {
    expect(snapshotFor("overdrawn", "icon").icons[0].sublabels).toEqual([
      "-$3.04",
    ])
  })

  it("shows the Console error without changing another provider's usage", () => {
    const snapshot = snapshotFor("mixed", "popover")
    const consoleSection = snapshot.sections.find(
      (section) => section.title === "Claude Console",
    )
    expect(consoleSection?.texts).toContain(
      "403 Client Error: Forbidden for url: https://platform.claude.com/api/organizations",
    )
    const otherSection = snapshot.sections.find(
      (section) => section.title === "Antigravity",
    )
    expect(otherSection?.texts).toContain("Gemini (5h)")
    expect(otherSection?.texts).toContain("Resets in 2h")
    expect(
      snapshotFor("mixed", "icon").icons.map((icon) => icon.tooltip),
    ).toEqual([
      "Claude Console: 403 Client Error: Forbidden for url: https://platform.claude.com/api/organizations",
      "Antigravity\n• Gemini (5h): 20% (resets in 2h)",
    ])
  })
})
