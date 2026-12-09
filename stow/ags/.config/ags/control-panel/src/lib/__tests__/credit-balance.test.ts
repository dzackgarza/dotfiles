import { execFileSync } from "node:child_process"
import { beforeAll, describe, expect, it } from "vitest"

type Item = {
  kind: "quota" | "label" | "box"
  text: string | null
  classes: string[]
  color: string
}

type Case = {
  icon: {
    credits: {
      index: number
      siblings: number
      orientation: number
      image: { iconName: string; pixelSize: number } | null
      label: string | null
      classes: string[]
    } | null
  }
  tooltip: string
  popover: { items: Item[] }
}

type Result = {
  hasIcon: boolean
  zero: Case
  minimum: Case
  thousand: Case
  absent: Case
}

const RED = "rgb(239,68,68)"
const GREEN = "rgb(34,197,94)"
let result: Result

beforeAll(() => {
  const output = execFileSync(
    "ags",
    ["run", `${import.meta.dirname}/credit-balance-harness.tsx`],
    {
      encoding: "utf-8",
      timeout: 30_000,
      env: {
        ...process.env,
        USAGE_TEST_INSTANCE: `credit-balance-${process.pid}`,
      },
    },
  )
  const match = /^CREDIT_BALANCE=(.*)$/m.exec(output)
  expect(match).not.toBeNull()
  result = JSON.parse(match![1]) as Result
}, 35_000)

function creditLabels(entry: Case): Item[] {
  return entry.popover.items.filter((item) =>
    item.text?.startsWith("AI credits"),
  )
}

describe("AI credit balance in the control panel", () => {
  it("resolves the bundled credit glyph in the icon theme", () => {
    expect(result.hasIcon).toBe(true)
  })

  it("shows the glyph and the amount as the last item under the icon", () => {
    expect(result.zero.icon.credits).toEqual({
      index: result.zero.icon.credits!.siblings - 1,
      siblings: 3,
      orientation: 0,
      image: { iconName: "ai-credits-symbolic", pixelSize: 8 },
      label: "0",
      classes: ["provider-reset-time"],
    })
    expect(result.thousand.icon.credits?.label).toBe("1000")
    expect(result.thousand.icon.credits?.classes).toEqual([
      "provider-reset-time",
    ])
  })

  it("shows a red credits line after the quota rows and before saved resets", () => {
    const kinds = result.zero.popover.items.map((item) => item.kind)
    expect(kinds).toEqual(["quota", "label", "box"])
    const [label] = creditLabels(result.zero)
    expect(label.text).toBe("AI credits: 0 left (50 needed to use)")
    expect(label.classes).toEqual(["popover-resets-text", "popover-credits-low"])
    expect(label.color).toBe(RED)
  })

  it("shows a green credits line when the amount reaches the minimum", () => {
    for (const entry of [result.minimum, result.thousand]) {
      const [label] = creditLabels(entry)
      expect(label.classes).toEqual(["popover-resets-text", "popover-credits-ok"])
      expect(label.color).toBe(GREEN)
    }
    expect(creditLabels(result.thousand)[0].text).toBe(
      "AI credits: 1000 left (50 needed to use)",
    )
  })

  it("shows no credits box or line when the snapshot has no balance", () => {
    expect(result.absent.icon.credits).toBeNull()
    expect(creditLabels(result.absent)).toEqual([])
    expect(result.absent.popover.items.map((item) => item.kind)).toEqual([
      "quota",
      "box",
    ])
  })

  it("puts the credits line after the rows and before saved resets in the tooltip", () => {
    expect(result.zero.tooltip.split("\n")).toEqual([
      "Antigravity",
      "• Gemini (5h): 20% (resets in 2h)",
      "AI credits: 0 left (50 needed to use)",
      "Saved resets: 1",
    ])
  })
})
