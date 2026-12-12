import { spawnSync } from "node:child_process"
import {
  closeSync,
  mkdirSync,
  openSync,
  readFileSync,
  writeFileSync,
} from "node:fs"
import { afterAll, beforeAll, describe, expect, it } from "vitest"
import * as z from "zod"

const INSTANCE = `claude-console-visual-${process.pid}`
const LOG = `${process.env.AI_REVIEW_CI_ARTIFACTS_DIR ?? "/tmp/opencode"}/ags-claude-console-${process.pid}.log`
const ARTIFACTS = `/home/dzack/gitclones/usage-limits/.specify/workflows/runs/ad1df8a7/ags-claude-console-artifacts-${process.pid}`

const snapshotSchema = z.object({
  case: z.string(),
  surface: z.enum(["icon", "popover"]),
  icons: z.array(
    z.object({
      tooltip: z.string(),
      unknownAvailability: z.boolean(),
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

beforeAll(() => {
  mkdirSync(ARTIFACTS, { recursive: true })
  const output = openSync(LOG, "w")
  const result = spawnSync(
    "ags",
    ["run", `${import.meta.dirname}/claude-console-usage-harness.tsx`],
    {
      encoding: "utf-8",
      timeout: 45_000,
      env: {
        ...process.env,
        USAGE_TEST_INSTANCE: INSTANCE,
        AI_REVIEW_CI_ARTIFACTS_DIR: ARTIFACTS,
      },
      stdio: ["ignore", output, output],
    },
  )
  closeSync(output)
  if (result.status !== 0 || result.error) {
    throw new Error(
      JSON.stringify({
        status: result.status,
        signal: result.signal,
        error: result.error?.message,
        stdout: result.stdout,
        stderr: result.stderr,
      }),
    )
  }
  const match = /^CONSOLE_USAGE=(.*)$/m.exec(readFileSync(LOG, "utf8"))
  if (match === null)
    throw new Error("harness returned no Console usage result")
  snapshots.push(...z.array(snapshotSchema).parse(JSON.parse(match[1])))
}, 50_000)

afterAll(() => {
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
  it("shows the positive Console balance and expiry without inventing a reset", () => {
    expect(snapshotFor("positive", "icon").icons[0].sublabels).toEqual([
      "$144.57",
    ])
    expect(snapshotFor("positive", "icon").icons[0].tooltip).toBe(
      "Claude Console\n• Claude Console credits: $144.57 left: 28%\n• Claude Console API credit (Ultra): $144.56 of $200.00 left, expires 2026-12-19: 28%",
    )
    expect(snapshotFor("positive", "popover").sections[0].texts).toEqual([
      "Claude Console",
      "Claude Console credits: $144.57 left",
      "28%",
      "Claude Console API credit (Ultra): $144.56 of $200.00 left, expires 2026-12-19",
      "28%",
    ])
  })

  it("shows a zero Console balance and its reported unavailability", () => {
    expect(snapshotFor("zero", "icon").icons[0].sublabels).toEqual(["$0.00"])
    expect(snapshotFor("zero", "icon").icons[0].tooltip).toBe(
      "Claude Console\nUsage unavailable",
    )
    expect(snapshotFor("zero", "popover").sections[0].texts).toEqual([
      "Claude Console",
      "Claude Console credits: $0.00 left",
    ])
  })

  it("shows an overdrawn balance and its reported unavailability", () => {
    expect(snapshotFor("overdrawn", "icon").icons[0].sublabels).toEqual([
      "-$3.04",
    ])
    expect(snapshotFor("overdrawn", "icon").icons[0].tooltip).toBe(
      "Claude Console\nUsage unavailable",
    )
    expect(snapshotFor("overdrawn", "popover").sections[0].texts).toEqual([
      "Claude Console",
      "Claude Console credits: -$3.04 left",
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
      "Antigravity\n• Gemini (5h): 20% (resets in 2h)\nAvailability unknown",
    ])
    expect(snapshotFor("mixed", "icon").icons[1].unknownAvailability).toBe(true)
  })

  it("reports unknown availability without inferring it from successful collection", () => {
    expect(snapshotFor("empty-availability", "icon").icons).toEqual([
      {
        tooltip: "ChatGPT Pro\nAvailability unknown",
        unknownAvailability: true,
        sublabels: [],
      },
    ])
    expect(
      snapshotFor("empty-availability", "popover").sections[0].texts,
    ).toEqual(["ChatGPT Pro"])
  })
})
