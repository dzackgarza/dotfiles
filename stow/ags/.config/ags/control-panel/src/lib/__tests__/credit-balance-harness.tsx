import { createState } from "ags"
import app from "ags/gtk4/app"
import GLib from "gi://GLib?version=2.0"
import { Gdk, Gtk } from "ags/gtk4"
import type {
  CreditBalance,
  ProviderSnapshot,
  UsageCollection,
} from "../../../services/claude-usage-fetcher"
import { ClaudeUsagePopover } from "../../../widget/ClaudeUsagePopover"
import {
  getProviderTooltipText,
  ProviderIcon,
} from "../../windows/control-center"
import style from "../../../style.scss"

const instanceName = GLib.getenv("USAGE_TEST_INSTANCE")
if (instanceName === null) throw new Error("USAGE_TEST_INSTANCE is required")

const CASES: Record<string, CreditBalance | null> = {
  zero: { label: "AI credits", amount: 0, minimum_for_use: 50 },
  minimum: { label: "AI credits", amount: 50, minimum_for_use: 50 },
  thousand: { label: "AI credits", amount: 1000, minimum_for_use: 50 },
  absent: null,
}

function snapshot(credit: CreditBalance | null): ProviderSnapshot {
  return {
    provider: "antigravity",
    display_name: "Antigravity",
    status: "ok",
    rows: [
      {
        identifier: "Gemini (5h)",
        pct_used: 20,
        reset_at: null,
        is_exhausted: false,
        time_until_reset: "in 2h",
      },
    ],
    availability: [],
    metadata: {},
    errors: [],
    account: null,
    saved_resets: {
      available_count: 1,
      applicable_now_count: 0,
      usage_url: "https://example.com",
    },
    credit_balance: credit,
  }
}

function collection(credit: CreditBalance | null): UsageCollection {
  return {
    version: "1",
    captured_at: new Date().toISOString(),
    providers: [snapshot(credit)],
  }
}

function children(root: Gtk.Widget): Gtk.Widget[] {
  const result: Gtk.Widget[] = []
  let child = root.get_first_child()
  while (child !== null) {
    result.push(child)
    child = child.get_next_sibling()
  }
  return result
}

function widgetsByClass(root: Gtk.Widget, name: string): Gtk.Widget[] {
  return children(root).flatMap((child) => [
    ...(child.get_css_classes().includes(name) ? [child] : []),
    ...widgetsByClass(child, name),
  ])
}

function labelText(widget: Gtk.Widget): string | null {
  return widget instanceof Gtk.Label ? widget.label : null
}

function rgba(widget: Gtk.Widget): string {
  return widget.get_color().to_string()
}

function iconState(button: Gtk.Widget) {
  const outer = children(button)[0]
  const inner = children(outer)[1]
  const innerChildren = children(inner)
  const box = innerChildren.find((child) =>
    child.get_css_classes().includes("provider-credits"),
  )
  if (box === undefined) return { credits: null }
  const [image, label] = children(box)
  return {
    credits: {
      index: innerChildren.indexOf(box),
      siblings: innerChildren.length,
      orientation: (box as Gtk.Box).orientation,
      image:
        image instanceof Gtk.Image
          ? { iconName: image.iconName, pixelSize: image.pixelSize }
          : null,
      label: labelText(label),
      classes: label.get_css_classes(),
    },
  }
}

function popoverState(window: Gtk.Widget) {
  const list = widgetsByClass(window, "popover-provider-list")[0]
  const section = children(children(list)[0])[2]
  const items = children(section).map((child) => ({
    kind: child.get_css_classes().includes("popover-section")
      ? "quota"
      : child instanceof Gtk.Label
        ? "label"
        : "box",
    text: labelText(child),
    classes: child.get_css_classes(),
    color: rgba(child),
  }))
  return { items }
}

app.start({
  instanceName,
  css: style,
  icons: "/home/dzack/dotfiles/stow/ags/.config/ags/control-panel/icons",
  main() {
    const display = Gdk.Display.get_default()
    if (display === null) throw new Error("No display")
    const [data, setData] = createState(collection(null))
    const [visible] = createState(false)
    const [loading] = createState(false)
    const [startedAt] = createState<number | null>(null)
    const [error] = createState("")
    const popover = ClaudeUsagePopover({
      visible,
      onVisibleChange: () => {},
      claudeUsageData: data,
      loading,
      refreshStartedAt: startedAt,
      refreshError: error,
      onRefresh: () => {},
    }) as Gtk.Window
    const host = new Gtk.Box()
    const window = new Gtk.Window({ child: host })
    window.add_css_class("NotificationCenter")
    const result: Record<string, unknown> = {
      hasIcon: Gtk.IconTheme.get_for_display(display).has_icon(
        "ai-credits-symbolic",
      ),
    }
    for (const [name, credit] of Object.entries(CASES)) {
      const provider = snapshot(credit)
      const button = ProviderIcon({ provider, onClicked: () => {} }) as Gtk.Widget
      host.append(button)
      setData(collection(credit))
      result[name] = {
        icon: iconState(button),
        tooltip: button.tooltipText,
        tooltipText: getProviderTooltipText(provider),
        popover: popoverState(popover),
      }
    }
    print(`CREDIT_BALANCE=${JSON.stringify(result)}`)
    app.quit()
  },
})
