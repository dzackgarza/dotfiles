import { createState } from "ags"
import app from "ags/gtk4/app"
import GLib from "gi://GLib?version=2.0"
import Gsk from "gi://Gsk?version=4.0"
import { Gtk } from "ags/gtk4"
import type { UsageCollection } from "../../../services/claude-usage-fetcher"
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
  const paintable = Gtk.WidgetPaintable.new(root)
  const snapshot = Gtk.Snapshot.new()
  paintable.snapshot(snapshot, root.get_width(), root.get_height())
  const surface = root.get_surface()
  if (surface === null) throw new Error("widget has no rendering surface")
  const renderer = Gsk.Renderer.new_for_surface(surface)
  const node = snapshot.to_node()
  print(
    `[DEBUG-a4f2] ${root.get_width()}x${root.get_height()} node=${node !== null}`,
  )
  const texture = renderer.render_texture(node, null)
  if (!texture.save_to_png(path)) throw new Error(`could not save ${path}`)
}

let currentSurface = "icon"
let hostWindow: Gtk.Window
let popover: Gtk.Window
let selectCase = (_name: string): void => {
  throw new Error("case selection is not ready")
}
let setSurface = (_surface: string): void => {
  throw new Error("surface selection is not ready")
}
let snapshot = (): string => {
  throw new Error("snapshots are not ready")
}
let afterFrame = (_callback: () => void): void => {
  throw new Error("frame callbacks are not ready")
}

app.start({
  instanceName,
  css: style,
  icons: "/home/dzack/dotfiles/stow/ags/.config/ags/control-panel/icons",
  requestHandler(argv, response) {
    const [command] = argv
    if (command.startsWith("case-")) selectCase(command.slice(5))
    else if (command.startsWith("surface-")) setSurface(command.slice(8))
    else if (command.startsWith("capture-")) {
      const directory = GLib.getenv("AI_REVIEW_CI_ARTIFACTS_DIR")
      if (directory === null)
        throw new Error("AI_REVIEW_CI_ARTIFACTS_DIR is required")
      setSurface(command.endsWith("-popover") ? "popover" : "icon")
      afterFrame(() => {
        saveTexture(
          currentSurface === "icon" ? hostWindow : popover,
          `${directory}/${command.slice(8)}.png`,
        )
        response(snapshot())
      })
      return
    } else if (command !== "snapshot")
      throw new Error(`unknown command: ${command}`)
    afterFrame(() => response(snapshot()))
  },
  main() {
    const [data, setData] = createState(CASES.positive)
    const [visible, setVisible] = createState(false)
    const [loading] = createState(false)
    const [startedAt] = createState<number | null>(null)
    const [refreshError] = createState("")
    const icons: Gtk.Widget[] = []
    const host = new Gtk.Box()
    hostWindow = new Gtk.Window({ child: host })
    hostWindow.title = "Claude Console test"
    hostWindow.add_css_class("NotificationCenter")
    popover = ClaudeUsagePopover({
      visible,
      onVisibleChange: setVisible,
      claudeUsageData: data,
      loading,
      refreshStartedAt: startedAt,
      refreshError,
      onRefresh: () => {},
    })
    let currentCase = "positive"

    const loadCase = (name: string) => {
      const collection: UsageCollection | undefined = CASES[name]
      if (collection === undefined) throw new Error(`unknown case: ${name}`)
      for (const icon of icons.splice(0)) host.remove(icon)
      for (const provider of collection.providers) {
        const icon = ProviderIcon({ provider, onClicked: () => {} })
        icons.push(icon)
        host.append(icon)
      }
      setData(collection)
      currentCase = name
    }

    selectCase = loadCase
    setSurface = (surface: string) => {
      if (surface !== "icon" && surface !== "popover") {
        throw new Error(`unknown surface: ${surface}`)
      }
      currentSurface = surface
      hostWindow.visible = surface === "icon"
      popover.visible = surface === "popover"
    }
    snapshot = () => {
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
    afterFrame = (callback) => {
      const target = currentSurface === "icon" ? hostWindow : popover
      target.add_tick_callback(() => {
        target.add_tick_callback(() => {
          callback()
          return false
        })
        return false
      })
    }
    loadCase("positive")
    hostWindow.visible = true
  },
})
