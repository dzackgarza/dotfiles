import { createState } from "ags"
import app from "ags/gtk4/app"
import GLib from "gi://GLib?version=2.0"
import Gsk from "gi://Gsk?version=4.0"
import { Gtk } from "ags/gtk4"
import {
  claudeUsageFromJson,
  type UsageCollection,
} from "../../../services/claude-usage-fetcher"
import { ClaudeUsagePopover } from "../../../widget/ClaudeUsagePopover"
import { ProviderIcon } from "../../windows/control-center"
import style from "../../../style.scss"
import { CASES } from "./claude-console-cases"

const instanceName = GLib.getenv("USAGE_TEST_INSTANCE")
if (instanceName === null) throw new Error("USAGE_TEST_INSTANCE is required")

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

function labels(root: Gtk.Widget): Gtk.Label[] {
  return children(root).flatMap((child) => [
    ...(child instanceof Gtk.Label ? [child] : []),
    ...labels(child),
  ])
}

function textByClass(root: Gtk.Widget, name: string): string | null {
  const widget = widgetsByClass(root, name)[0]
  return widget instanceof Gtk.Label ? widget.label : null
}

function saveTexture(root: Gtk.Window, path: string): void {
  const content = root.get_child()
  if (content === null) throw new Error("window has no content")
  const paintable = Gtk.WidgetPaintable.new(content)
  const snapshot = Gtk.Snapshot.new()
  paintable.snapshot(snapshot, root.get_width(), root.get_height())
  const surface = root.get_surface()
  if (surface === null) throw new Error("widget has no rendering surface")
  const renderer = Gsk.Renderer.new_for_surface(surface)
  const texture = renderer.render_texture(snapshot.to_node(), null)
  const saved = texture.save_to_png(path)
  renderer.unrealize()
  if (!saved) throw new Error(`could not save ${path}`)
}

app.start({
  instanceName,
  css: style,
  icons: "/home/dzack/gitclones/dotfiles/stow/ags/.config/ags/control-panel/icons",
  main() {
    const [data, setData] = createState(
      claudeUsageFromJson(JSON.stringify(CASES.positive)),
    )
    const [visible, setVisible] = createState(false)
    const [loading] = createState(false)
    const [startedAt] = createState<number | null>(null)
    const [refreshError] = createState("")
    const iconSets = Object.fromEntries(
      Object.entries(CASES).map(([name, collection]) => [
        name,
        claudeUsageFromJson(JSON.stringify(collection)).providers.map(
          (provider) => ProviderIcon({ provider, onClicked: () => {} }),
        ),
      ]),
    )
    const icons: Gtk.Widget[] = []
    const host = new Gtk.Box()
    const hostWindow = new Gtk.Window({ child: host })
    hostWindow.title = "Claude Console test"
    hostWindow.add_css_class("NotificationCenter")
    const popover: Gtk.Window = ClaudeUsagePopover({
      visible,
      onVisibleChange: setVisible,
      claudeUsageData: data,
      loading,
      refreshStartedAt: startedAt,
      refreshError,
      onRefresh: () => {},
    })
    const captures = [
      "positive",
      "zero",
      "overdrawn",
      "mixed",
      "empty-availability",
    ].flatMap((name) => [
      { name, surface: "icon" },
      { name, surface: "popover" },
    ])
    const snapshots: unknown[] = []
    let currentCase = "positive"
    let currentSurface = "icon"
    let nextCapture = 0

    const loadCase = (name: string) => {
      const collection: UsageCollection = claudeUsageFromJson(
        JSON.stringify(CASES[name]),
      )
      if (collection === undefined) throw new Error(`unknown case: ${name}`)
      for (const icon of icons.splice(0)) host.remove(icon)
      for (const icon of iconSets[name]) {
        icons.push(icon)
        host.append(icon)
      }
      setData(collection)
      currentCase = name
    }

    const setSurface = (surface: string) => {
      if (surface !== "icon" && surface !== "popover") {
        throw new Error(`unknown surface: ${surface}`)
      }
      currentSurface = surface
      hostWindow.visible = surface === "icon"
      popover.visible = surface === "popover"
    }

    const snapshot = () => {
      const list = widgetsByClass(popover, "popover-provider-list")[0]
      const sections =
        list === undefined
          ? []
          : children(list).map((section) => ({
              title: textByClass(section, "popover-title"),
              texts: labels(section).map((label) => label.label),
            }))
      return JSON.stringify({
        case: currentCase,
        surface: currentSurface,
        icons: icons.map((icon) => {
          if (!(icon instanceof Gtk.Button))
            throw new Error("provider icon is not a button")
          const buttonLabels = labels(icon).map((label) => ({
            text: label.label,
            classes: label.get_css_classes(),
          }))
          return {
            tooltip: icon.tooltipText,
            unknownAvailability:
              widgetsByClass(icon, "provider-dot-unknown").length === 1,
            sublabels: buttonLabels
              .filter((label) =>
                label.classes.some((name) =>
                  name.startsWith("provider-reset-time"),
                ),
              )
              .map((label) => label.text),
          }
        }),
        sections,
      })
    }

    const captureNext = () => {
      if (nextCapture === captures.length) {
        print(`CONSOLE_USAGE=${JSON.stringify(snapshots)}`)
        app.quit()
        return false
      }
      const capture = captures[nextCapture]
      nextCapture += 1
      loadCase(capture.name)
      setSurface(capture.surface)
      const target = currentSurface === "icon" ? hostWindow : popover
      const captureWhenMapped = () => {
        target.add_tick_callback(() => {
          target.add_tick_callback(() => {
            const directory = GLib.getenv("AI_REVIEW_CI_ARTIFACTS_DIR")
            if (directory === null) {
              throw new Error("AI_REVIEW_CI_ARTIFACTS_DIR is required")
            }
            saveTexture(
              target,
              `${directory}/${capture.name}-${capture.surface}.png`,
            )
            snapshots.push(JSON.parse(snapshot()))
            captureNext()
            return false
          })
          return false
        })
      }
      if (!target.get_mapped()) {
        target.connect_after("map", captureWhenMapped)
      } else {
        captureWhenMapped()
      }
      return false
    }

    loadCase("positive")
    hostWindow.visible = true
    captureNext()
  },
})
